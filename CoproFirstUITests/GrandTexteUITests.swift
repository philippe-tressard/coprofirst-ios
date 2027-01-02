// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import UIKit
import XCTest

/// #33 — en très grand texte (AX5), sur CHAQUE écran de menu (les onglets de la barre,
/// puis chaque entrée de « Plus », l'espace CS compris quand le compte y a droit) :
/// le titre reste en ligne et se lit en entier, et aucun libellé de « Plus » ne se
/// coupe au milieu d'un mot. Toujours lancé en AX5 : c'est le garde-fou.
/// `TEST_RUNNER_CAPTURES=<dossier>` y laisse une capture par écran ; `TEST_RUNNER_THEME`
/// en change le thème (`LancementCaptures`).
final class GrandTexteUITests: XCTestCase {
    private let ax5 = UITraitCollection(preferredContentSizeCategory: .accessibilityExtraExtraExtraLarge)
    /// Le bord gauche du premier libellé de « Plus » : les suivants s'y alignent.
    private var colonne: CGFloat?

    @MainActor
    func testEnAX5ChaqueTitreSeLitEtPlusNeCoupeAucunMot() throws {
        let app = LancementCaptures.lancer(taille: .ax5)
        parcourir(app, ecran: { verifierTitre(app, ecran: $0) }, entree: verifierLibelleEntier)
    }

    /// Les mêmes écrans à la taille par défaut, pour montrer que rien n'y a bougé :
    /// des captures seulement, quand un dossier est demandé.
    @MainActor
    func testCapturesALaTailleParDefaut() throws {
        guard ProcessInfo.processInfo.environment["CAPTURES"] != nil else {
            throw XCTSkip("captures seulement (TEST_RUNNER_CAPTURES)")
        }
        let app = LancementCaptures.lancer(taille: .parDefaut)
        parcourir(
            app,
            ecran: { ecran in
                XCTAssertTrue(app.navigationBars.firstMatch.apparait())
                LancementCaptures.capturer(ecran + "-defaut")
            }, entree: { _ in })
    }

    /// #900, #911 — sur une feuille de saisie, un titre trop long se coupait entre « Annuler » et « Enregistrer »
    /// (« Nouvell… ») : il passe en tête du contenu, entier, et se dit une seule fois. À la taille par défaut aussi,
    /// sur un iPhone ; un titre court reste dans la barre (`TitreDeFeuilleTests`).
    @MainActor
    func testEnAX5LeTitreDUneFeuilleSeLitEnEntierEtUneSeuleFois() throws {
        verifierLeTitreEnTete(ouvrirUneDemandeDAcces(.ax5), capture: "feuille-titre-ax5")
    }

    @MainActor
    func testALaTailleParDefautUnTitreTropLongPasseEnTete() throws {
        try XCTSkipIf(UIDevice.current.userInterfaceIdiom == .pad, "sur iPad, la barre le montre en entier")
        verifierLeTitreEnTete(ouvrirUneDemandeDAcces(.parDefaut), capture: "feuille-titre-defaut")
    }

    @MainActor
    private func verifierLeTitreEnTete(_ app: XCUIApplication, capture: String) {
        let titre = app.elementAcces("feuille.titre")
        XCTAssertTrue(titre.apparait(), "le titre en tête du contenu")
        XCTAssertEqual(titre.label, Self.demandeDAcces)
        let dits = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", Self.demandeDAcces))
        XCTAssertEqual(dits.count, 1, "pas une fois de plus par la barre")
        LancementCaptures.capturer(capture)
    }

    private static let demandeDAcces = "Nouvelle demande d'accès"

    @MainActor
    private func ouvrirUneDemandeDAcces(_ taille: LancementCaptures.Taille) -> XCUIApplication {
        let app = LancementCaptures.lancer(taille: taille, arguments: ["-lien", "https://tilleuls.example.com/mon-lot"])
        let gestes = app.elementAcces("acces.gestes")
        app.toucher(app.elementAcces("onglet.badges"), jusqua: gestes)
        let feuille = app.navigationBars[Self.demandeDAcces]
        app.choisir(app.elementAcces("acces.geste.demander"), dans: gestes, jusqua: feuille)
        return app
    }

    /// Chaque onglet, puis chaque entrée de « Plus » (le dernier onglet) : `entree` sur
    /// l'entrée dans la liste, `ecran` une fois l'écran ouvert.
    @MainActor
    private func parcourir(_ app: XCUIApplication, ecran: (String) -> Void, entree: (XCUIElement) -> Void) {
        let barre = app.tabBars.firstMatch
        XCTAssertTrue(barre.apparait())
        let onglets = barre.buttons.count
        XCTAssertGreaterThan(onglets, 1)
        for rang in 0..<onglets {
            // Jusqu'à l'onglet retenu : un toucher perdu de la barre du bas se reprend (#478).
            let bouton = barre.buttons.element(boundBy: rang)
            let retenu = barre.buttons
                .matching(NSPredicate(format: "label == %@ AND isSelected == true", bouton.label)).firstMatch
            app.toucher(bouton, jusqua: retenu)
            ecran(rang == onglets - 1 ? "plus" : "onglet-\(rang + 1)")
        }
        let identifiants = entreesDePlus(app)
        XCTAssertTrue(identifiants.contains("plus.profil"), "toute la liste « Plus », jusqu'au Profil")
        for identifiant in identifiants {
            let ligne = app.buttons[identifiant]
            ligne.defilerJusquA(app)
            entree(ligne)
            ligne.tap()
            ecran(identifiant)
            // Revient à la racine de « Plus », jusqu'à l'entrée quittée.
            app.toucher(barre.buttons.element(boundBy: onglets - 1), jusqua: app.buttons[identifiant])
        }
    }

    /// Les identifiants des entrées de « Plus », dans l'ordre. En AX5 la liste dépasse
    /// l'écran, et une cellule hors de l'écran n'existe pas encore : on la fait défiler JUSQU'À
    /// SA DERNIÈRE ENTRÉE LUE, « À propos » (`PresentationNavigationTests` tient qu'elle ferme la
    /// liste). « Rien de neuf après un glisser » n'est pas la fin : un glisser perdu sous charge
    /// laisse aussi les mêmes entrées (PR #396, exécution 45564835015, #390).
    @MainActor
    private func entreesDePlus(_ app: XCUIApplication) -> [String] {
        let entrees = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'plus.'"))
        XCTAssertTrue(entrees.firstMatch.apparait(), "la liste « Plus » est là")
        let derniere = "plus.a-propos"
        var vus: [String] = []
        for _ in 0..<8 {
            vus += entrees.allElementsBoundByIndex.map(\.identifier).filter { !vus.contains($0) }
            if vus.contains(derniere) { break }
            app.swipeUp()
        }
        XCTAssertTrue(vus.contains(derniere), "la fin de « Plus », lue à sa dernière entrée (\(derniere))")
        return vus
    }

    /// Le titre de l'écran : dans la barre, en ligne (pas un grand titre), et entier —
    /// sa largeur affichée est sa largeur naturelle à la police plafonnée des barres, à
    /// quelques pour cent près (le crénage de la barre : ~96 %). Un titre tronqué en
    /// perd bien plus (« Mes lots… » : 57 %).
    @MainActor
    private func verifierTitre(_ app: XCUIApplication, ecran: String) {
        let barre = app.navigationBars.firstMatch
        XCTAssertTrue(barre.apparait(), "\(ecran) : une barre de navigation")
        let texte = barre.identifier
        let titre = barre.staticTexts[texte]
        LancementCaptures.capturer(ecran + "-ax5")
        guard titre.apparait() else {
            return XCTFail("\(ecran) : le titre « \(texte) » n'est pas dans la barre (chassé par ses boutons)")
        }
        let police = UIFont.preferredFont(forTextStyle: .headline, compatibleWith: plafondDesBarres)
        XCTAssertLessThanOrEqual(
            titre.frame.height, police.lineHeight * 1.5,
            "\(ecran) : « \(texte) » est un titre en ligne, pas un grand titre")
        let naturelle = (texte as NSString).size(withAttributes: [.font: serif(police)]).width
        XCTAssertGreaterThanOrEqual(
            titre.frame.width, naturelle * 0.9, "\(ecran) : « \(texte) » se lit en entier, sans « … »")
    }

    /// Un libellé de « Plus » ne prend pas plus de lignes qu'il n'a de mots — un mot
    /// coupé en syllabes (« An-nuaire ») en prendrait une de plus — et ne déborde pas
    /// de son entrée : un mot trop large pour elle, ni coupé ni rapetissé, la recentre
    /// et la décale de la colonne des autres libellés.
    @MainActor
    private func verifierLibelleEntier(_ entree: XCUIElement) {
        let libelle = entree.label
        let mots = libelle.split(separator: " ").count
        // Le texte seul : la plus basse des zones de texte de l'entrée (l'autre réunit
        // le pictogramme et le libellé, pour VoiceOver).
        guard let texte = entree.staticTexts.allElementsBoundByIndex.min(by: { $0.frame.height < $1.frame.height })
        else { return XCTFail("« \(libelle) » : aucun texte dans l'entrée") }
        let ligne = UIFont.preferredFont(forTextStyle: .body, compatibleWith: ax5).lineHeight
        let lignes = Int((texte.frame.height / ligne).rounded())
        XCTAssertGreaterThan(lignes, 0, "« \(libelle) » : un texte mesurable")
        XCTAssertLessThanOrEqual(
            lignes, mots, "« \(libelle) » : \(lignes) ligne(s) pour \(mots) mot(s) — un mot est coupé")
        let bord = texte.frame.minX
        if let colonne {
            XCTAssertEqual(bord, colonne, accuracy: 1, "« \(libelle) » déborde de son entrée : décalé de la colonne")
        } else {
            colonne = bord
        }
    }

    /// Les barres ne grossissent plus au-delà de la plus grande taille ordinaire
    /// (`ApparenceNavigation.tailleMaximale`).
    private var plafondDesBarres: UITraitCollection {
        UITraitCollection(preferredContentSizeCategory: .extraExtraExtraLarge)
    }

    private func serif(_ police: UIFont) -> UIFont {
        let graisse: [UIFontDescriptor.TraitKey: Any] = [.weight: UIFont.Weight.semibold]
        let gras = police.fontDescriptor.addingAttributes([.traits: graisse])
        return UIFont(descriptor: gras.withDesign(.serif) ?? gras, size: police.pointSize)
    }

}

extension XCUIElement {
    /// Fait défiler l'écran jusqu'à rendre l'élément touchable : la liste est longue en
    /// AX5, et une cellule sortie de l'écran n'existe plus. Vers le bas, puis vers le haut.
    @MainActor
    fileprivate func defilerJusquA(_ app: XCUIApplication) {
        // Arrivé vers le bas, le haut n'est pas tenté : `repeter` rend `true`.
        for versLeBas in [true, false] {
            let atteint = Attente.repeter(auPlus: 8, tantQue: !(exists && isHittable)) {
                if versLeBas { app.swipeUp() } else { app.swipeDown() }
            }
            if atteint { break }
        }
    }
}
