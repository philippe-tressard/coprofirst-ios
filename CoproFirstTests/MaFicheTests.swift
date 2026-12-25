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
        let personnes: [PersonneDeFiche] = personnesNommees(fiche)
        #expect(!personnes.isEmpty)
        for personne in personnes {
            #expect(personne.fiche == nil, "\(personne.nom) : aucune fiche à ouvrir")
            let sansCoordonnee: Bool = personne.courriel == nil && personne.telephone == nil
            #expect(sansCoordonnee, "\(personne.nom) : aucune coordonnée")
        }
        #expect(fiche.aVerifier.isEmpty)
    }

    /// Toutes les personnes que la fiche nomme, ajoutées une liste à la fois : d'une seule expression, le
    /// compilateur de la CI ne la résolvait pas.
    private func personnesNommees(_ fiche: FicheDePersonne) -> [PersonneDeFiche] {
        var nommees: [PersonneDeFiche] = []
        for lot in fiche.lots {
            nommees += lot.occupants
            nommees += lot.coproprietaires
        }
        for bail in fiche.baux {
            nommees.append(bail.locataire)
            nommees.append(bail.bailleur)
        }
        for delegation in fiche.delegations {
            nommees.append(delegation.mandant)
            nommees.append(delegation.aidant)
        }
        for acces in fiche.acces { nommees += acces.porteurs }
        for dossier in fiche.dossiers {
            if let auteur = dossier.auteur { nommees.append(auteur) }
        }
        return nommees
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
