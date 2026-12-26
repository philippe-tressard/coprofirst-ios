// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

#if DEBUG
// Une chaîne JSON ne se coupe pas : la phrase servie tient sur sa ligne.
/// GET /reglement de l'API simulée — `EtatReglement`, lu par le type GÉNÉRÉ puis par le MÊME branchement que le
/// service réel, et jugé contre le contrat par `scripts/verifier-fixtures.py`. La phrase sous le champ est celle
/// de coprofirst#4131, au-dessus du plancher et pas encore publiée.
enum FixturesReglement {
    typealias Reponse = ReponseSimulee

    // swiftlint:disable line_length
    static let etat = #"""
        {"disponible": true, "texte_disponible": true, "lien_reglement": null,
         "avertissement_question": "Votre question part telle quelle à l'assistant : n'y mettez ni nom ni autre donnée personnelle."}
        """#
    // swiftlint:enable line_length

    static let parSchema: [Reponse] = [Reponse(nom: "etat", schema: "EtatReglement", json: etat)]

    static let auDessus = AuDessusDuPlancher(
        schema: "EtatReglement", champs: ["avertissement_question"], contrat: "4.22.0")

    static func etatLu(_ json: String = etat) throws -> EtatReglement {
        EtatReglement(
            try Relecture.generee(Components.Schemas.EtatReglement.self, json: json), corps: Data(json.utf8))
    }
}
#endif
