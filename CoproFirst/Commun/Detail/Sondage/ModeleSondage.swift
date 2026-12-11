// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// Un sondage, tel que GET /sondages/{id} le sert (`SondageDetail`, typé par le contrat),
/// et l'identifiant du compte (GET /auth/me) : on ne signale pas son propre commentaire.
struct DetailSondage: Hashable, Sendable {
    let id: Int
    let question: String
    let description: String?
    var options: [OptionSondage]
    var monVote: Int?
    let cloture: Bool
    let clotureLe: Date?
    /// La décision du serveur (`resultats_visibles`) — jamais recomposée (#397 du site).
    let resultatsVisibles: Bool
    var commentaires: [ReponseCommunaute]
    let moi: Int?

    /// `nb_votes` absent compte pour 0 : sans ce repli, la somme n'aurait pas de sens.
    var totalVotes: Int { options.reduce(0) { $0 + ($1.nbVotes ?? 0) } }
    /// Ouvert et pas encore voté : la règle de la fiche du site, sur les champs servis.
    var peutVoter: Bool { !cloture && monVote == nil }
    /// Les barres se montrent AVANT le vote, au-dessus du formulaire, quand le serveur
    /// les rend visibles (le site, 16/11/2026) — elles remplacent le décompte par choix.
    var resultatsAvantVote: Bool { peutVoter && resultatsVisibles }
    /// Visibles et le sondage encore ouvert : le décompte peut bouger, les barres le disent.
    var resultatsProvisoires: Bool { resultatsVisibles && !cloture }
}

struct OptionSondage: Hashable, Sendable, Identifiable {
    let id: Int
    let libelle: String
    /// L'option demande une précision (« Précisez votre réponse »).
    let champLibre: Bool
    /// Absent quand les résultats sont masqués — jamais 0 : « personne n'a voté » serait faux.
    var nbVotes: Int?
    /// La part de l'option, de 0 à 100, ARRONDIE PAR LE SERVEUR (`part`, contrat 2.14.0,
    /// coprofirst#3060) — jamais recalculée ici (#391). Absente avec `nbVotes`.
    var part: Int?
    /// Les précisions des votants, servies avec les résultats.
    var reponsesLibres: [String]
}

/// Ce que POST /sondages/{id}/voter reçoit (`VoteBody`) : un texte vide n'est pas envoyé.
struct VoteSondage: Hashable, Sendable {
    var option: Int?
    var reponseLibre = ""
    var commentaire = ""
    var charteAcceptee = false

    static func nettoye(_ texte: String) -> String? {
        let propre = texte.trimmingCharacters(in: .whitespacesAndNewlines)
        return propre.isEmpty ? nil : propre
    }

    /// Ce qui manque encore, dans l'ordre où le site le dit ; `nil` : le vote peut partir.
    func manque(champLibre: Bool) -> String? {
        if option == nil { return TextesSondage.choisir }
        if champLibre, Self.nettoye(reponseLibre) == nil { return TextesSondage.preciserManque }
        if !charteAcceptee { return TextesSondage.charteManque }
        return nil
    }
}

/// Les mots de la fiche d'un sondage du site (`sondages/[id]/+page.svelte`,
/// `ResultatsSondage.svelte`), écrits une fois.
enum TextesSondage {
    static var titre: String { Langue.texte("Sondage") }
    static var ouvert: String { Langue.texte("Ouvert") }
    static var cloture: String { Langue.texte("Clôturé") }
    static var choisir: String { Langue.texte("Sélectionnez une option") }
    static var preciser: String { Langue.texte("Précisez votre réponse") }
    static var preciserInvite: String { Langue.texte("Décrivez votre réponse…") }
    static var preciserManque: String { Langue.texte("Merci de préciser votre réponse dans le champ prévu") }
    static var commentaire: String { Langue.texte("Commentaire") }
    static var commentaireInvite: String { Langue.texte("Partagez votre point de vue…") }
    static var charte: String {
        Langue.texte("""
            Je m'engage à rester respectueux envers tous les membres de la résidence. Tout propos \
            irrespectueux pourra entraîner la suppression du commentaire et la suspension de mon compte.
            """)
    }
    static var charteManque: String { Langue.texte("Vous devez accepter la charte de respect") }
    static var voter: String { Langue.texte("Voter") }
    static var envoi: String { Langue.texte("Envoi…") }
    static var voteEnregistre: String { Langue.texte("Vote enregistré") }
    static var monVote: String { Langue.texte("Mon vote ✓") }
    static var resultatsMasques: String {
        Langue.texte("Les résultats de ce sondage ne seront visibles qu'après sa clôture.")
    }
    static var resultatsProvisoires: String { Langue.texte("Résultats provisoires : le sondage est encore ouvert.") }
    static var commentaireInviteFil: String { Langue.texte("Votre commentaire sur ce sondage…") }
    static var commentairePublie: String { Langue.texte("Commentaire publié") }
    static var commentaireSupprime: String { Langue.texte("Commentaire supprimé") }

    /// « Clôturé le 02/04/2026 », « Clôture le 02/04/2026 » : une phrase par cas.
    static func clotureLe(_ date: Date, close: Bool) -> String {
        let jour = FormatsDuSite.dateCourte(date)
        return close ? Langue.texte("Clôturé le \(jour)") : Langue.texte("Clôture le \(jour)")
    }

    /// « 1 vote », « 12 votes » — le nombre déjà formaté (`FormatsDuSite.nombre`). 0 a sa clé :
    /// l'anglais y met le pluriel (« 0 votes »), le français garde « 0 vote » (#540).
    static func votes(_ nombre: Int) -> String {
        if nombre == 0 { return Langue.texte("0 vote") }
        let compte = FormatsDuSite.nombre(nombre)
        return nombre > 1 ? Langue.texte("\(compte) votes") : Langue.texte("\(compte) vote")
    }

    /// « 💬 Commentaires (3) ».
    nonisolated static func commentaires(_ nombre: Int) -> String {
        Langue.texte("💬 Commentaires (\(String(nombre)))")
    }
}

extension DetailSondage {
    /// Un sondage tel que le contrat le type (`SondageDetail`).
    init(_ lu: Components.Schemas.SondageDetail, moi: Int?) {
        self.init(
            id: lu.id, question: lu.question, description: lu.description,
            options: (lu.options ?? []).map(OptionSondage.init),
            monVote: lu.monVote, cloture: lu.cloture ?? false, clotureLe: lu.clotureLe,
            resultatsVisibles: lu.resultatsVisibles ?? false,
            commentaires: (lu.commentaires ?? []).map(ReponseCommunaute.init), moi: moi)
    }
}

extension OptionSondage {
    init(_ lue: Components.Schemas.OptionFiche) {
        self.init(
            id: lue.id, libelle: lue.libelle, champLibre: lue.champLibre ?? false, nbVotes: lue.nbVotes, part: lue.part,
            reponsesLibres: lue.reponsesLibres ?? [])
    }
}
