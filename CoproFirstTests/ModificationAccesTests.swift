// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import Testing

@testable import CoproFirst

// La dernière modification d'un accès du parc et son auteur (#719, contrat 3.16.0) : lues du
// type généré, dites comme la colonne du site (`TableParcAcces.svelte`).

@Suite struct ModificationAccesTests {
    @Test func leParcLitLaDateEtSonAuteur() throws {
        let parc = try FixturesBadgesCS.parcLu()
        let avecAuteur = try #require(parc.first { $0.id == "vigik-1" })
        #expect(avecAuteur.modifieLe != nil)
        #expect(avecAuteur.modifiePar == "Céleste Inventé")
        let sansAuteur = try #require(parc.first { $0.id == "vigik-4" })
        #expect(sansAuteur.modifieLe != nil, "modifié avant que le serveur ne garde l'auteur")
        #expect(sansAuteur.modifiePar == nil)
        let jamais = try #require(parc.first { $0.id == "vigik-2" })
        #expect(jamais.modifieLe == nil && jamais.modifiePar == nil, "un accès jamais modifié ne dit rien")
    }

    @Test func laPhraseNommeLAuteurQuandIlEstConnu() throws {
        let jour = try #require(ISO8601DateFormatter().date(from: "2026-12-18T10:30:00Z"))
        let quand = FormatsDuSite.dateCourte(jour)
        #expect(
            TextesBadgesCS.modification(le: jour, par: "Céleste Inventé") == "Modifié le \(quand) par Céleste Inventé")
        #expect(TextesBadgesCS.modification(le: jour, par: nil) == "Modifié le \(quand)")
        #expect(TextesBadgesCS.modification(le: nil, par: "Céleste Inventé") == nil, "sans date, rien à dire")
    }

    @Test func unAuteurBlancNEstPasUnAuteur() throws {
        let lu = try Relecture.generee(
            [Components.Schemas.AccesAdminOut].self,
            json: #"""
            [{"id": 8, "code": "9", "porteur_id": null, "porteur_nom": "—", "porteur_rang": 1, "porteur_cle": "",
              "lot_id": null, "lot_libelle": null, "perimetre_cible": [], "perimetre_libelle": "", "statut": "actif",
              "chez_locataire": false, "cree_le": "2026-02-10T09:00:00Z",
              "modifie_le": "2026-12-18T10:30:00Z", "modifie_par_nom": "   "}]
            """#)
        #expect(AccesDuParc(.vigik, try #require(lu.first)).modifiePar == nil)
    }
}
