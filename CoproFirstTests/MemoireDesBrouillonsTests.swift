// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Testing

@testable import CoproFirst

// Ce qu'on a écrit dans une page sans l'envoyer (#863) : gardé par champ et par élément, et jamais
// au-delà de la résidence ouverte — un brouillon ne passe pas d'un compte à l'autre.

@MainActor
private func parcoursAvecBrouillon() throws -> Parcours {
    let suite = "fr.coprofirst.tests.brouillons.\(UUID().uuidString)"
    let reglages = try #require(UserDefaults(suiteName: suite))
    let parcours = Parcours(
        service: ServiceSimule(delai: .zero),
        connues: InstallationsConnues(reglages: reglages, coffre: CoffreEnMemoire()))
    parcours.ouvrir(ServiceSimule.residence)
    parcours.brouillons.noter("Toujours disponible ?", sous: "reponse.annonce.21")
    return parcours
}

@MainActor @Suite struct MemoireDesBrouillonsTests {
    private func lu(_ parcours: Parcours, _ cle: String = "reponse.annonce.21") -> String? {
        parcours.brouillons.reprendre(String.self, sous: cle)
    }

    @Test func unBrouillonEstCeluiDeSonElement() throws {
        let parcours = try parcoursAvecBrouillon()
        #expect(lu(parcours) == "Toujours disponible ?")
        #expect(lu(parcours, "reponse.annonce.22") == nil)
        parcours.brouillons.noter(String?.none, sous: "reponse.annonce.21")
        #expect(lu(parcours) == nil)
    }

    @Test func unEnvoiRateRemetLaSaisieSaufSiLOnAReecrit() throws {
        let parcours = try parcoursAvecBrouillon()
        parcours.brouillons.oublier("reponse.annonce.21")
        parcours.brouillons.remettre("Toujours disponible ?", sous: "reponse.annonce.21")
        #expect(lu(parcours) == "Toujours disponible ?")
        parcours.brouillons.noter("Autre chose", sous: "reponse.annonce.21")
        parcours.brouillons.remettre("Toujours disponible ?", sous: "reponse.annonce.21")
        #expect(lu(parcours) == "Autre chose")
    }

    /// Les choix d'une liste (profil et bâtiment demandés) : une valeur facultative se reprend telle quelle.
    @Test func unChoixFacultatifSeReprend() throws {
        let parcours = try parcoursAvecBrouillon()
        let statut: String? = "locataire"
        let batiment: Int? = nil
        parcours.brouillons.noter(Optional(statut), sous: "profil.demande.statut")
        parcours.brouillons.remettre(batiment, sous: "profil.demande.batiment")
        #expect(parcours.brouillons.reprendre(String?.self, sous: "profil.demande.statut") == statut)
        #expect((parcours.brouillons.reprendre(Int?.self, sous: "profil.demande.batiment") ?? nil) == nil)
    }

    @Test func ouvrirUneAutreResidenceLOublie() throws {
        let parcours = try parcoursAvecBrouillon()
        parcours.ouvrir(ServiceSimule.demo)
        #expect(lu(parcours) == nil)
    }

    @Test func revenirALaConnexionLOublie() throws {
        let parcours = try parcoursAvecBrouillon()
        parcours.revenirALaConnexion(ServiceSimule.residence, avis: nil)
        #expect(lu(parcours) == nil)
    }

    @Test func oublierToutesLesResidencesLOublie() async throws {
        let parcours = try parcoursAvecBrouillon()
        await parcours.oublierTout()
        #expect(lu(parcours) == nil)
    }
}
