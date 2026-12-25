// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Testing

@testable import CoproFirst

/// « Ma fiche » (#792, coprofirst#4026) : ce que l'app tire de `GET /ma-fiche`.
struct MaFicheTests {
    @Test func lesDeuxServicesLaServent() {
        let _: any ServiceMaFiche = ServiceAPI()
        let _: any ServiceMaFiche = ServiceSimule()
    }

    @Test func desAutresLeNomSeul() throws {
        let fiche = try FixturesMaFiche.fiche()
        let personnes =
            fiche.lots.flatMap { $0.occupants + $0.coproprietaires }
            + fiche.baux.flatMap { [$0.locataire, $0.bailleur] }
            + fiche.delegations.flatMap { [$0.mandant, $0.aidant] }
            + fiche.acces.flatMap(\.porteurs) + fiche.dossiers.compactMap(\.auteur)
        #expect(!personnes.isEmpty)
        for personne in personnes {
            #expect(personne.fiche == nil, "\(personne.nom) : aucune fiche à ouvrir")
            #expect(personne.courriel == nil && personne.telephone == nil, "\(personne.nom) : aucune coordonnée")
        }
        #expect(fiche.aVerifier.isEmpty)
    }

    @Test func deuxHomonymesRestentDeux() throws {
        let fiche = try FixturesMaFiche.fiche()
        #expect(fiche.lots.first?.coproprietaires.map(\.nom) == ["Camille EXEMPLE", "Camille EXEMPLE"])
    }

    @Test func laNoteDeLOccupantNEstPasLeCommentaireDuConseil() throws {
        let badge = try #require(try FixturesMaFiche.fiche().acces.first)
        #expect(badge.noteOccupant == "Ouvre aussi le local vélos.")
        #expect(badge.acces.commentaire == nil)
    }

    @Test func unEtatServiSansCodeSAffiche() throws {
        #expect(try FixturesMaFiche.fiche().delegations.first?.statut.libelle == "Active")
    }

    @Test func lePiedDitDocumentPersonnel() {
        let jour = Date(timeIntervalSince1970: 0)
        #expect(TextesFiches.pied(le: jour, deSoi: true).hasSuffix(TextesFiches.documentPersonnel))
        #expect(!TextesFiches.pied(le: jour).contains(TextesFiches.documentPersonnel))
        #expect(Langue.texte("document personnel", dans: .en) == "personal document")
    }
}
