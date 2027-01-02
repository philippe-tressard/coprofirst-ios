// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// Les demandes de badge de « Mes lots & accès » (#908, coprofirst#4370), sur l'API simulée : le suivi, « Ma liste est à jour », le motif et le coût annoncé.
final class DemandesDeBadgeUITests: XCTestCase {
    /// Une demande de badge (#908) : « Mes demandes » dit le suivi
    /// servi, « Ma liste est à jour » retire son encart ; le motif se choisit, ce que la demande coûtera se lit
    /// avant l'envoi, et la demande envoyée paraît aussitôt.
    @MainActor
    func testUneDemandeDitSonMotifEtSeSuit() throws {
        // Par son lien : la barre du bas n'existe pas sur iPad (#221).
        let app = LancementCaptures.lancer(arguments: ["-lien", "https://tilleuls.example.com/mon-lot"])
        app.toucher(app.elementAcces("onglet.badges"), jusqua: app.elementAcces("acces.demande.34.suivi"))
        XCTAssertTrue(app.elementAcces("acces.demande.19").apparait(), "les deux types ensemble")
        let liste = app.elementAcces("acces.demande.34.liste")
        Attente.repeter(auPlus: 8, tantQue: !liste.isHittable) { app.swipeUp() }
        app.capturerAcces("acces-7-mes-demandes", dans: self)
        // Le bouton part avec l'encart, et se grise pendant l'envoi : rejoué, il ne confirme pas deux fois.
        app.toucherJusquaDisparition(liste)
        XCTAssertTrue(app.libelleAcces("Merci, le conseil syndical en est informé").apparait())

        app.toucher(app.elementAcces("acces.gestes"))
        app.toucher(app.elementAcces("acces.geste.demander"))
        XCTAssertTrue(app.navigationBars["Nouvelle demande d'accès"].apparait())
        app.toucher(app.elementAcces("acces.demande.lot"))
        app.toucher(app.libelleAcces("Bât. A / Logement 21 (lot 15)"))
        // Le titre se lit en tête de la feuille (#911) : le prix et le motif sont sous le pli.
        let prix = app.elementAcces("acces.demande.facturation")
        XCTAssertTrue(app.amener(prix, pourLire: true), "le prix, avant l'envoi")
        // Sans motif, rien ne part.
        let grise = app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier == %@ AND isEnabled == false", "acces.feuille.enregistrer")
        ).firstMatch
        XCTAssertTrue(grise.exists, "« Enregistrer » attend le motif")
        let motif = app.elementAcces("acces.demande.raison.perte")
        app.amener(motif)
        app.retenir(motif)
        XCTAssertTrue(grise.disparait())
        app.capturerAcces("acces-8-demande-motif", dans: self)
        app.toucher(
            app.elementAcces("acces.feuille.enregistrer"), jusqua: app.libelleAcces("Demande envoyée au conseil"))
        XCTAssertTrue(app.elementAcces("acces.demande.35.suivi").apparait(), "« Reçue », en tête de la liste")
    }
}
