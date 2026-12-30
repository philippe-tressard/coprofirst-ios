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
///   « Délier » l'ôte.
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
    }

    /// Les fiches du conseil ont un logement ; le syndic n'habite pas ici.
    let localiser: Bool
    /// La résidence relie par le prénom ET le nom (`VersionContrat.inscritParPrenom`). Avant, le nom seul : le
    /// prénom n'y demande rien, et l'écran ne dit pas qu'il en faut un.
    let parPrenom: Bool
    /// Le lien de la fiche vient d'une frappe, pas encore enregistré.
    private var lienDeLaFrappe = false
    /// Le nom saisi attend son logement.
    private var aLoger = false
    /// Une question est partie, sa réponse n'est pas là : l'écran ne dit pas encore « aucun ».
    private var enAttente = false
    private var numero = 0
    private var derniere: Question?

    init(localiser: Bool, parPrenom: Bool) {
        self.localiser = localiser
        self.parPrenom = parPrenom
    }

    /// Une frappe dans `champ` : rend la question à poser, `nil` s'il n'y en a pas. Avant la porte, le prénom ne
    /// change rien : la question du nom encore en attente reste la question.
    mutating func frappe(_ champ: ChampDuNom, prenom: String?, nom: String?, lien: inout Int?) -> Question? {
        if champ == .prenom && !parPrenom { return enAttente ? derniere : nil }
        numero += 1
        if lienDeLaFrappe {
            lien = nil
            lienDeLaFrappe = false
        }
        if champ == .nom && localiser { aLoger = true }
        let nom = Self.net(nom)
        enAttente = nom.count >= Self.nomMin
        derniere = enAttente
            ? Question(numero: numero, nom: nom, prenom: Self.net(prenom).nulSiVide, localiser: aLoger) : nil
        return derniere
    }

    /// La réponse à `question` : pose le lien trouvé si la fiche n'en a pas, et rend le logement à poser.
    mutating func reponse(a question: Question, _ trouve: Rapprochement, lien: inout Int?) -> Rapprochement? {
        guard question.numero == numero else { return nil }
        enAttente = false
        aLoger = false
        if let trouve = trouve.userId, lien == nil {
            lien = trouve
            lienDeLaFrappe = true
        }
        return trouve.batimentId != nil || trouve.etage != nil ? trouve : nil
    }

    /// La question n'a pas eu de réponse (réseau, refus) : la saisie reprend la main, et l'écran redit ce qu'il
    /// sait — sans cela « Aucun inscrit lié… » se taisait jusqu'à la frappe suivante. Le logement reste à
    /// demander ; l'échec d'une question dépassée ne change rien.
    mutating func echec(de question: Question) {
        guard question.numero == numero else { return }
        enAttente = false
    }

        /// « Délier » : le lien s'ôte, enregistré ou non, et la réponse encore en route est écartée — elle le reposerait
    /// sous le doigt. La frappe suivante redemande.
    mutating func delier(_ lien: inout Int?) {
        lien = nil
        lienDeLaFrappe = false
        numero += 1
        enAttente = false
    }

    /// « Aucun inscrit lié » ne se dit qu'une fois le prénom saisi et deux lettres du nom (`sansCorrespondance` de
    /// `CarteMembre.svelte`), et jamais pendant qu'une question est en route : la phrase clignoterait à chaque lettre.
    /// Une fiche ouverte sans lien, ou déliée, la dit donc d'emblée, comme sur le site.
    func sansCorrespondance(prenom: String?, nom: String?, lien: Int?) -> Bool {
        parPrenom && lien == nil && !enAttente && !Self.net(prenom).isEmpty && Self.net(nom).count >= Self.nomMin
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
