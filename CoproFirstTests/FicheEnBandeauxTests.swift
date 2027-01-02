// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Testing

@testable import CoproFirst

// La Fiche de « Ma résidence » en bandeaux (#936) : ce que chacun compte, ce qu'une rubrique illisible dit,
// et la rubrique qu'un lien ouvre.

struct FicheEnBandeauxTests {
    private let copropriete = #"{"id": 1, "nom": "Essai", "adresse": "1 rue d'Essai", "exercice_libelle": "2026"}"#
    private let residence = Installation(
        adresse: URL(string: "https://fiche.test")!, nom: "Résidence", aUnLogo: false,
        versionContrat: VersionContrat.plancher.description)

    private func fiche(_ corps: [String: String]) async throws -> ContenuFiche {
        let servis = corps.merging(["/copropriete": copropriete]) { donne, _ in donne }
        let service = ServiceAPI(transport: { _ in TransportParRoute(corps: servis) })
        return try #require(try await service.fiche(residence))
    }

    /// Une panne des règles passait pour « aucune règle » ; lue et vide, une rubrique dit bien 0.
    @Test func uneRubriqueIllisibleNeCompteRienEtLaisseLesAutres() async throws {
        let contenu = try await fiche(["/documents": "[]", "/diagnostics/types": "[]"])
        #expect(contenu.compte(.regles) == nil, "404 : on n'a pas pu lire")
        #expect(contenu.enEchec[.regles] == .depuisLecture(404))
        #expect(contenu.compte(.plans) == 0 && contenu.compte(.diagnostics) == 0)
    }

    /// Des documents illisibles emportaient la Fiche entière, identité comprise.
    @Test func desDocumentsIllisiblesNEmportentPasLaFiche() async throws {
        let contenu = try await fiche(["/regles-residence": "[]", "/diagnostics/types": "[]"])
        #expect(contenu.fiche.nom == "Essai")
        #expect([.plans, .reglement, .comptesRendus].allSatisfy { contenu.compte($0) == nil })
        #expect(contenu.compte(.regles) == 0)
    }

    @Test func leBandeauDesDiagnosticsNeCompteQueCeQuIlMontre() {
        let contenu = Apercu.contenuFiche
        #expect(contenu.diagnostics.count == 3)
        #expect(contenu.compte(.diagnostics) == 2, "le type non applicable ne se montre pas")
        #expect(contenu.compte(.identite) == nil, "l'identité ne se plie pas")
    }

    @Test(arguments: [
        ("doc-10", RubriqueFiche.plans), ("doc-20", .reglement), ("doc-31", .comptesRendus), ("diag-5", .diagnostics),
        ("diag-999", nil), ("doc-999", nil),
    ])
    func unLienMeneALaRubriqueQuiPorteLeDocument(ancre: String, rubrique: RubriqueFiche?) throws {
        let cible = try #require(CibleDeLaFiche(ancre: ancre))
        #expect(Apercu.contenuFiche.rubrique(de: cible) == rubrique)
    }

    @Test(arguments: [nil, "", "doc", "doc-", "doc-x", "pub-4", "diag-3-2"])
    func uneAutreAncreNeViseRien(ancre: String?) {
        #expect(CibleDeLaFiche(ancre: ancre) == nil)
    }

    @Test @MainActor func unSeulBandeauOuvertALaFois() {
        let etat = EtatDeLaFiche()
        #expect(etat.ouverte == nil, "tous pliés à l'arrivée")
        etat.basculer(.plans)
        etat.basculer(.regles)
        #expect(etat.ouverte == .regles)
        etat.basculer(.regles)
        #expect(etat.ouverte == nil)
    }

    @Test func lAnglaisDitLeDernierFaitCommeLeSite() throws {
        let jour = try #require(FormatsDuSite.lire("2026-03-01"))
        #expect(TextesCarnet.lePlusRecent(jour, dans: .en).hasPrefix("Most recent: "))
        #expect(Langue.texte("Chargement impossible", dans: .en) == "Unable to load")
    }
}
