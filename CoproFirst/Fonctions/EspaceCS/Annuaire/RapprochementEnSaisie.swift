// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Le champ qu'on vient de saisir : le prénom ne dit rien du logement.
enum ChampDuNom: Sendable {
    case prenom, nom
}

/// Ce qu'une frappe demande au serveur, et ce que la fiche garde de sa réponse (`rapprochementParNom` de
/// `annuaire-rapprochement.ts`, coprofirst#4368, #907). L'inscrit se relie par le prénom ET le nom, le logement par
/// le nom ; la règle est au serveur, la fiche ne fait que la DEMANDER.
///
/// - Un lien trouvé en chemin se retire à la frappe suivante, AVANT la question : « Jean » désigne quelqu'un d'autre
///   que « Jean-Baptiste », et le `PUT` garde le lien qu'on lui envoie. Un lien ENREGISTRÉ ne bouge pas : seul
///   « Délier » l'ôte. La fiche renommée, lui reste : le serveur dit s'il est encore cette personne (#924).
/// - Seule la DERNIÈRE réponse compte : la réponse lente à « Ber » n'écrase pas celle de « Bernard ».
/// - Un nom saisi attend son logement : la question du prénom, partie avant la réponse, le demande à sa place.
struct RapprochementEnSaisie: Equatable, Sendable {
    /// Le nom le plus court qui vaille une question — le serveur n'en cherche pas plus court.
    static let nomMin = 2

    struct Question: Hashable, Sendable {
        /// Le rang de la frappe : deux frappes qui posent la même question la reposent.
        let numero: Int
        let nom: String
        let prenom: String?
        let localiser: Bool
        /// L'inscrit que la fiche garde malgré la frappe.
        let userId: Int?
    }

    /// Les fiches du conseil ont un logement ; le syndic n'habite pas ici.
    let localiser: Bool
    /// Le lien de la fiche vient d'une frappe, pas encore enregistré.
    private var lienDeLaFrappe = false
    /// Le nom saisi attend son logement.
    private var aLoger = false
    /// La question sans réponse : l'écran ne dit pas encore « aucun », et l'enregistrement la repose (#924).
    private(set) var question: Question?
    private var numero = 0

    init(localiser: Bool) {
        self.localiser = localiser
    }

    /// Une frappe dans `champ` : rend la question à poser, `nil` s'il n'y en a pas. L'inscrit se relie par le
    /// prénom ET le nom (coprofirst#4368, au plancher depuis v4.82.4) : une frappe dans l'un ou l'autre redemande —
    /// et ce qui avait été décidé du lien (délié, gardé) valait pour le nom d'avant.
    @discardableResult
    mutating func frappe(_ champ: ChampDuNom, prenom: String?, nom: String?, lien: inout LienInscrit) -> Question? {
        numero += 1
        if lienDeLaFrappe {
            lien = LienInscrit()
            lienDeLaFrappe = false
        }
        lien.retire = false
        lien.garde = false
        if champ == .nom && localiser { aLoger = true }
        let nom = Self.net(nom)
        question = nom.count < Self.nomMin
            ? nil
            : Question(
                numero: numero, nom: nom, prenom: Self.net(prenom).nulSiVide, localiser: aLoger, userId: lien.userId)
        return question
    }

    /// La réponse à `question` : pose le lien trouvé si la fiche n'en a pas, et rend le logement à poser.
    mutating func reponse(a question: Question, _ trouve: Rapprochement, lien: inout LienInscrit) -> Rapprochement? {
        guard question == self.question else { return nil }
        self.question = nil
        aLoger = false
        if lien.userId != nil {
            lien.aRevoir = trouve.aRevoir
        } else if let userId = trouve.userId {
            lien = LienInscrit(userId: userId, inscrit: trouve.inscrit)
            lienDeLaFrappe = true
        }
        return trouve.batimentId != nil || trouve.etage != nil ? trouve : nil
    }

    /// La question n'a pas eu de réponse (réseau, refus) : la saisie reprend la main, et l'écran redit ce qu'il
    /// sait — sans cela « Aucun inscrit lié… » se taisait jusqu'à la frappe suivante. Le logement reste à
    /// demander ; l'échec d'une question dépassée ne change rien.
    mutating func echec(de question: Question) {
        guard question == self.question else { return }
        self.question = nil
    }

    /// La fiche est enregistrée : son lien ne vient plus d'une frappe, et la question d'avant n'a plus d'objet — le
    /// serveur vient d'y répondre.
    mutating func enregistre() {
        lienDeLaFrappe = false
        question = nil
    }

    /// « Délier » : le lien s'ôte, enregistré ou non, et la réponse encore en route est écartée — elle le reposerait
    /// sous le doigt. La frappe suivante redemande.
    mutating func delier(_ lien: inout LienInscrit) {
        lien = LienInscrit(retire: true)
        lienDeLaFrappe = false
        numero += 1
        question = nil
    }

    /// « Aucun inscrit lié » ne se dit qu'une fois le prénom saisi et deux lettres du nom (`sansCorrespondance` de
    /// `CarteMembre.svelte`), et jamais pendant qu'une question est en route : la phrase clignoterait à chaque lettre.
    /// Une fiche ouverte sans lien, ou déliée, la dit donc d'emblée, comme sur le site.
    func sansCorrespondance(prenom: String?, nom: String?, lien: LienInscrit) -> Bool {
        lien.userId == nil && question == nil && !Self.net(prenom).isEmpty && Self.net(nom).count >= Self.nomMin
    }

    /// Ce qu'une question est devenue.
    enum Issue: Equatable, Sendable {
        /// Une frappe l'a remplacée, ou la feuille s'est fermée : rien ne s'écrit.
        case annulee
        case echec
        case trouve(Rapprochement)
    }

    /// La pause d'une frappe avant sa question : on ne demande pas à chaque lettre.
    static let pause = Duration.milliseconds(350)

    private static func net(_ texte: String?) -> String { (texte ?? "").trimmingCharacters(in: .whitespaces) }
}

extension RapprochementEnSaisie.Question {
    /// Pose la question après la pause d'une frappe. Annulée pendant la pause, elle ne part pas ; annulée en
    /// route, sa réponse — ou son échec — ne compte plus.
    @MainActor
    func poser(
        apres pause: Duration = RapprochementEnSaisie.pause,
        _ rapprocher: (Self) async throws -> Rapprochement
    ) async -> RapprochementEnSaisie.Issue {
        guard (try? await Task.sleep(for: pause)) != nil else { return .annulee }
        let trouve = try? await rapprocher(self)
        if Task.isCancelled { return .annulee }
        return trouve.map(RapprochementEnSaisie.Issue.trouve) ?? .echec
    }
}
