// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Testing

@testable import CoproFirst

// `RENDU_COMMENTAIRE` (#553, coprofirst#3343) : la phrase générée d'un avis dans la langue du
// lecteur, le texte libre à l'octet — les exemples du site.

/// Les traductions anglaises du catalogue : les débuts de groupe (sans leur espace finale) et
/// les motifs — celles que lit un lecteur en anglais.
private func anglais() -> (prefixes: [String: String], motifs: [String: String]) {
    func en(_ cle: String) -> String { Langue.texte(LocalizedStringResource(String.LocalizationValue(cle)), dans: .en) }
    // La clé est une valeur, pas un littéral : `LocalizationValue(cle)` la cherche telle quelle au catalogue.
    let prefixes = Dictionary(uniqueKeysWithValues: [TablesNotations.phraseForts, TablesNotations.phraseFaibles].map {
        ($0, en($0.trimmingCharacters(in: .whitespaces)))
    })
    let motifs = Dictionary(uniqueKeysWithValues: (TablesNotations.pointsForts + TablesNotations.pointsFaibles).map {
        ($0, en($0))
    })
    return (prefixes, motifs)
}

@Test func laPhraseGenereeSeLitEnAnglaisCommeSurLeSite() {
    let (prefixes, motifs) = anglais()
    #expect(AvisSaisi.rendu(
        "Points forts : délai respecté, travail soigné. Points faibles : retard.", prefixes: prefixes, motifs: motifs)
        == "Strengths: on time, high-quality workmanship. Weaknesses: late.")
    #expect(AvisSaisi.rendu(
        "Points forts : pièces fournies, interlocuteur réactif. Points faibles : travail à refaire, facture "
            + "contestée, intervenant injoignable.", prefixes: prefixes, motifs: motifs)
        == "Strengths: documentation provided, responsive. Weaknesses: work needs redoing, invoice disputed, "
            + "contractor unreachable.", "les huit motifs, traduits comme le site")
    let libre = "\n  Réparé au second passage. "
    #expect(AvisSaisi.rendu("Points faibles : retard." + libre, prefixes: prefixes, motifs: motifs)
        == "Weaknesses: late." + libre, "le texte libre à l'octet, sans trim")
}

@Test func unCommentaireQuiRessembleResteIntact() {
    let (prefixes, motifs) = anglais()
    for libre in ["Points forts : ponctuel.", "Points forts : délai respecté, ponctuel.", "Rien à signaler.", ""] {
        #expect(AvisSaisi.rendu(libre, prefixes: prefixes, motifs: motifs) == libre, "un motif hors des listes")
    }
}

@Test func unLecteurEnFrancaisLitLeCommentaireALOctet() {
    for enregistre in ["Points forts : délai respecté, travail soigné. Points faibles : retard.",
                       "Points faibles : retard.\nRéparé au second passage.",
                       "  Points forts : travail soigné.  \nlibre ", "Astreinte joignable de nuit.",
    ] {
        #expect(AvisSaisi.rendu(enregistre) == enregistre, "la langue des tests : le français")
    }
}

// L'aperçu « Commentaire généré » de la saisie (#593, coprofirst#3416) : la phrase dans la langue
// de l'auteur, par la règle de lecture ; ce qui PART reste la phrase française, relue partout.
@Test func lApercuDeLaSaisieSeLitEnAnglaisEtLEnvoiResteEnFrancais() {
    let (prefixes, motifs) = anglais()
    var saisie = AvisSaisi()
    saisie.etat = "mauvais"
    saisie.forts = ["délai respecté"]
    saisie.faibles = ["retard", "facture contestée"]
    saisie.libre = "Réparé au second passage."
    #expect(AvisSaisi.rendu(saisie.genere, prefixes: prefixes, motifs: motifs)
        == "Strengths: on time. Weaknesses: late, invoice disputed.")
    #expect(saisie.genere == "Points forts : délai respecté. Points faibles : retard, facture contestée.")
    #expect(saisie.envoi(prestataire: 1, contrat: nil, ajoutRequis: false)?.commentaire
        == "Points forts : délai respecté. Points faibles : retard, facture contestée.\nRéparé au second passage.",
        "l'envoi : la phrase française, puis le texte libre")
    #expect(saisie.apercu == AvisSaisi.rendu(saisie.genere), "l'aperçu : la règle de lecture")
    #expect(saisie.apercu == saisie.genere, "la langue des tests : le français")
    #expect(AvisSaisi().apercu.isEmpty, "rien de coché : rien à rendre")
}
