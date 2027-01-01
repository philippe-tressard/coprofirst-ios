// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Testing

@testable import CoproFirst

// Le parc des badges se groupe sur la clé SERVIE du porteur, plus sur son nom (#937, coprofirst#4424,
// contrat 4.55.0) : deux homonymes sont deux lignes. Lu comme le serveur le sert, par le type généré.
// Tous les noms sont inventés.

/// Des accès au même nom affiché. `cles` : celle de chacun, dans l'ordre.
private func servis(cles: [String]) throws -> [AccesDuParc] {
    let lignes = zip(1..., cles).map { numero, cle in
        """
        {"id": \(numero), "code": "V-000\(numero)", "porteur_id": null, "porteur_nom": "Alix Exemple",
         "porteur_rang": 1, "porteur_cle": "\(cle)", "lot_id": 12,
         "lot_libelle": "Logement 12", "perimetre_cible": [], "perimetre_libelle": "", "statut": "actif",
         "chez_locataire": false, "cree_le": "2026-02-10T09:00:00Z"}
        """
    }
    return try FixturesBadgesCS.lu(.vigik, json: "[" + lignes.joined(separator: ",") + "]")
}

@Suite struct ParcParCleTests {
    @Test func deuxHomonymesADeuxClesSontDeuxPorteurs() throws {
        let groupes = GroupeDuParc.par(try servis(cles: ["c:21", "c:35", "c:21"]))
        #expect(groupes.map { $0.acces.map(\.numero) } == [[1, 3], [2]], "la même clé réunit, deux clés séparent")
        // La clé ne s'affiche pas : les deux lignes disent le nom servi, et se distinguent pour l'écran.
        #expect(groupes.map(\.titre) == ["Alix Exemple", "Alix Exemple"])
        #expect(Set(groupes.map(\.id)).count == 2)
    }

    @Test func unHomonymeOuvertNOuvrePasLAutre() throws {
        let parc = try servis(cles: ["c:21", "c:35", "c:21"])
        var pli = PliDuParc()
        let groupes = pli.groupes(parc)
        #expect(pli.ouvert(groupes) == nil, "deux lignes : rien ne s'ouvre seul")
        pli.basculer(groupes[1], parmi: groupes)
        #expect(pli.ouvert(groupes) == groupes[1].cle)
        #expect(pli.ouvert(groupes) != groupes[0].cle)
        // La recherche ne lit pas la clé : elle n'est pas un texte de la ligne.
        pli.recherche = "c:35"
        #expect(pli.groupes(parc).isEmpty)
    }
}
