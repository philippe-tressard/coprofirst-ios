// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

#if DEBUG
/// Les recherches que l'API simulée sert à « Fiches » (#746, contrat 4.4.0) : le JSON de
/// `GET /admin/fiches/recherche`, pour les personnes et pour les lots. Les fiches elles-mêmes sont dans
/// `FixturesFichesPersonne` et `FixturesFichesLot`. Tout est inventé ; Camille (11) est le compte du parcours
/// simulé. Une personne sans compte porte `type: "lot"` et le numéro de son lot, comme le serveur, et la
/// référence de SA fiche (`FixturesFichesSansCompte`).
enum FixturesFiches {
    typealias Reponse = ReponseSimulee

    static let personnes = #"""
        {
          "lignes": [
            {"type": "personne", "id": 11, "titre": "Camille EXEMPLE", "sous_titre": "Copropriétaire résident",
             "liens": ["Logement 21 (lot 15)", "Local à vélos (lot 417)"], "sans_compte": false, "nb_a_verifier": 0},
            {"type": "personne", "id": 12, "titre": "Dominique FICTIF", "sous_titre": "Locataire",
             "liens": ["Logement (lot 31)"], "sans_compte": false, "nb_a_verifier": 1},
            {"type": "lot", "id": 31, "titre": "Désirée MODÈLE", "sous_titre": "Sans compte",
             "liens": ["Logement (lot 31)"], "sans_compte": true, "nb_a_verifier": 0,
             "fiche_sans_compte": "bail-8"}
          ],
          "filtres": {
            "batiments": [{"valeur": "1", "libelle": "Bât. A"}, {"valeur": "2", "libelle": "Bât. B"}],
            "etages": [{"valeur": "2", "libelle": "2ème étage"}, {"valeur": "3", "libelle": "3ème étage"}],
            "natures": [{"valeur": "logement", "libelle": "Logement"}, {"valeur": "annexe", "libelle": "Annexe"}]
          }
        }
        """#

    static let lots = #"""
        {
          "lignes": [
            {"type": "lot", "id": 15, "titre": "Logement 21 (lot 15)", "sous_titre": "Bât. A · 2ème étage",
             "liens": ["Camille EXEMPLE"], "nb_a_verifier": 0, "coproprietaire": "Camille EXEMPLE",
             "rang_coproprietaire": 1},
            {"type": "lot", "id": 31, "titre": "Logement (lot 31)", "sous_titre": "Bât. B · 3ème étage",
             "liens": ["Alix MODÈLE", "Dominique FICTIF", "Désirée MODÈLE"], "nb_a_verifier": 1,
             "coproprietaire": "Alix MODÈLE", "rang_coproprietaire": 2}
          ],
          "filtres": {
            "batiments": [{"valeur": "1", "libelle": "Bât. A"}, {"valeur": "2", "libelle": "Bât. B"}],
            "etages": [{"valeur": "2", "libelle": "2ème étage"}, {"valeur": "3", "libelle": "3ème étage"}],
            "natures": [{"valeur": "logement", "libelle": "Logement"}, {"valeur": "annexe", "libelle": "Annexe"}]
          }
        }
        """#

    static let parSchema: [Reponse] = [
        Reponse(nom: "fichesPersonnes", schema: "ResultatRecherche", json: personnes),
        Reponse(nom: "fichesLots", schema: "ResultatRecherche", json: lots),
    ]

    static func trouvees(_ objet: CriteresFiches.Objet) throws -> FichesTrouvees {
        let json = objet == .lots ? lots : personnes
        return FichesTrouvees(try Relecture.generee(Components.Schemas.ResultatRecherche.self, json: json))
    }
}
#endif
