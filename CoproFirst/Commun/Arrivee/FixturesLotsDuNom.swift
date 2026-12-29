// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI

#if DEBUG
/// Les lots à confirmer de l'installation simulée, à la forme de leurs routes (contrat 4.33.0). Toutes les
/// personnes sont inventées.
enum FixturesLotsDuNom {
    typealias Reponse = ReponseSimulee

    /// Le compte 501, à valider : le fichier ne dit que son nom de famille, que porte aussi quelqu'un d'autre.
    static let auNomDeFamille = #"""
        {"lignes": [{"import_id": 81, "nom_du_fichier": "EXEMPLE", "nom_du_lot": "Logement 24 (lot 24)"},
                    {"import_id": 82, "nom_du_fichier": "EXEMPLE", "nom_du_lot": "Cave (lot 25)"}],
         "porteurs": [{"nom_affiche": "Sacha EXEMPLE", "lots": ["Logement 12 (lot 12)", "Parking (lot 44)"],
                       "identique": false}]}
        """#

    /// Le compte 503, aidant, donc sans question d'arrivée : une autre personne a son nom ET son prénom.
    static let homonyme = #"""
        {"lignes": [{"import_id": 83, "nom_du_fichier": "MODÈLE ALIX", "nom_du_lot": "Logement 33 (lot 33)"}],
         "porteurs": [{"nom_affiche": "Alix MODÈLE", "lots": [], "identique": true}]}
        """#

    /// La fiche 11, au compte actif.
    static let surLaFiche = #"""
        {"lignes": [{"import_id": 84, "nom_du_fichier": "EXEMPLE", "nom_du_lot": "Cave (lot 26)"}], "porteurs": []}
        """#

    static let parSchema: [Reponse] = [
        Reponse(nom: "lotsDuNom", schema: "LotsDuNom", json: auNomDeFamille),
        Reponse(nom: "lotsDUnHomonyme", schema: "LotsDuNom", json: homonyme),
        Reponse(nom: "lotsDuNomFiche", schema: "LotsDuNom", json: surLaFiche),
    ]

    static func parCompte() throws -> [Int: LotsDuNom] {
        try [501: auNomDeFamille, 503: homonyme, 11: surLaFiche].mapValues {
            LotsDuNom(try Relecture.generee(Components.Schemas.LotsDuNom.self, json: $0))
        }
    }
}

extension ServiceSimule: ServiceLotsDuNom {
    func lotsDuNom(duCompte compte: Int, dans installation: Installation) async throws -> LotsDuNom {
        try modifierSimule(depuis: FixturesLotsDuNom.parCompte) { $0[compte] ?? LotsDuNom() }
    }

    func confirmer(
        lotsDuNom lignes: [Int], duCompte compte: Int, dans installation: Installation
    ) async throws -> LotsDuNom {
        try await Task.sleep(for: .milliseconds(300))
        return try retirer(lotsDuNom: lignes, duCompte: compte)
    }

    /// Comme le serveur, à la validation et sur la fiche : un lot qui n'est plus proposé refuse tout.
    @discardableResult
    func retirer(lotsDuNom lignes: [Int], duCompte compte: Int) throws -> LotsDuNom {
        try modifierSimule(depuis: FixturesLotsDuNom.parCompte) { parCompte in
            var restants = parCompte[compte] ?? LotsDuNom()
            guard Set(lignes).isSubset(of: restants.lots.map(\.id)) else {
                throw ErreurService.refus(.init(phrase: "Ces lots ne sont plus proposés pour ce nom : relisez-les"))
            }
            restants.lots.removeAll { lignes.contains($0.id) }
            parCompte[compte] = restants
            return restants
        }
    }
}
#endif
