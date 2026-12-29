// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// Une feuille longue garde « Annuler » et son bouton d'envoi quand on descend (#884). iOS 27 replie
/// la barre de navigation au défilement : les deux quittaient l'écran et l'arbre d'accessibilité.
/// Sous iOS 26, la barre ne se replie pas : la CI ne peut pas voir ce défaut, le poste seul.
final class FeuilleLongueUITests: XCTestCase {
    @MainActor
    func testLesBoutonsRestentEnBasDUneFeuille() throws {
        let app = LancementCaptures.lancer(ecran: "affaires")
        let ouvrir = app.elementAcces("affaires.nouvelle"), envoyer = app.elementAcces("nouvelle.envoyer")
        app.toucherLOnglet(app.libelleAcces("Dossiers"), jusqua: ouvrir)
        app.toucher(ouvrir, jusqua: envoyer)
        LancementCaptures.capturer("feuille-longue-1-haut")

        XCTAssertTrue(app.amenerAuBout(app.elementAcces("nouvelle.depuisLeSite")), "le bas de la feuille")
        LancementCaptures.capturer("feuille-longue-2-bas")
        XCTAssertTrue(envoyer.exists, "« Envoyer » reste dans la barre")
        XCTAssertTrue(app.libelleAcces("Annuler").exists, "« Annuler » aussi")
        XCTAssertGreaterThanOrEqual(envoyer.frame.minY, app.ecran.minY, "et à l'écran")
    }
    /// La porte du compte est un plein écran, mais « Se déconnecter » en est la seule sortie : au très
    /// grand texte, son contenu défile, et le même repli la retirait (Duo fermé, #884).
    @MainActor
    func testSeDeconnecterResteEnBasDeLaPorte() throws {
        let app = LancementCaptures.lancer(taille: .ax5, arguments: ["-compte", "temporaire"])
        let sortie = app.elementAcces("residence.deconnecter")
        XCTAssertTrue(sortie.apparait(), "la porte du mot de passe temporaire")

        XCTAssertTrue(app.amenerAuBout(app.elementAcces("motDePasse.valider")), "le bas de la porte")
        LancementCaptures.capturer("porte-bas")
        XCTAssertTrue(sortie.exists, "« Se déconnecter » reste dans la barre")
        XCTAssertGreaterThanOrEqual(sortie.frame.minY, app.ecran.minY, "et à l'écran")
    }
}
