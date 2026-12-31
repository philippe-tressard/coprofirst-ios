// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// Les gestes qui ne sont pas IDEMPOTENTS (#384, #468) : un interrupteur, un dépliage. Touchés
/// deux fois, ils se défont — leur reprise se décide sur leur VALEUR, jamais sur un élément qui
/// apparaît (`toucher(_:jusqua:)`, Gestes.swift).
/// S'y ajoute le toucher au bord d'une pastille (`toucherAuBord`, #888) : un point choisi, pas le centre du visible.
extension XCUIApplication {
    /// BASCULER un interrupteur (#340, #468), puis attendre sa VALEUR : « 0 » devient « 1 », ou
    /// l'inverse. Sous charge, un toucher perdu ne la change pas. Le 29/11/2026, sur #465
    /// (run 46306923302), le second accord de ConfirmationHoteUITests a été touché et la
    /// connexion est restée fermée. Le toucher est donc rejoué au plus `Attente.reprises` fois,
    /// chaque reprise au journal, et seulement si la valeur n'a pas changé : basculer deux fois
    /// défait le geste. Le geste porte à droite de la ligne, puisque le libellé d'une ligne de
    /// formulaire ne bascule pas. Avec `auLibelle`, c'est le toucher commun, qui amène l'élément
    /// à l'écran : il sert au libellé qui bascule lui aussi (le second accord). `toucher`
    /// refuse un interrupteur : il se touche ici et nulle part ailleurs.
    @MainActor
    func basculer(
        _ interrupteur: XCUIElement, auLibelle: Bool = false, file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertTrue(interrupteur.apparait(), "à basculer : \(interrupteur) absent", file: file, line: line)
        guard let avant = interrupteur.value as? String, ["0", "1"].contains(avant) else {
            XCTFail(
                "à basculer : \(interrupteur) sans valeur d'interrupteur (« \(interrupteur.value ?? "?") »)",
                file: file, line: line)
            return
        }
        let voulue = avant == "1" ? "0" : "1"
        let valeur = (condition: "value == '\(voulue)'", dite: "la valeur « \(voulue) »")
        jusquaLaValeur(interrupteur, valeur, file: file, line: line) {
            if auLibelle {
                toucherUneFois(interrupteur, essais: 10, file: file, line: line)
            } else {
                immobile(interrupteur)
                interrupteur.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
            }
        }
    }

    /// Un interrupteur passé à un toucher sans attente de valeur est REFUSÉ (#468) : rejoué, il
    /// basculerait deux fois. Le point commun est `basculer`, et le refus le nomme.
    @MainActor
    func refuserUnInterrupteur(
        _ element: XCUIElement, _ present: Bool, file: StaticString, line: UInt
    ) -> Bool {
        guard present, element.elementType == .switch else { return false }
        XCTFail("\(element) est un interrupteur : app.basculer(_:) attend sa valeur (#468)", file: file, line: line)
        return true
    }

    /// `geste`, puis l'attente de la VALEUR de `element` (#384, #468) — `valeur.condition`, un
    /// prédicat ; `valeur.dite`, ce que le journal en dit —, rejoué au plus
    /// `Attente.reprises` fois et seulement tant qu'elle n'est pas venue — chaque reprise au journal.
    /// Pour un geste qui n'est pas idempotent (un dépliage, un interrupteur) : c'est l'état qui
    /// décide d'une reprise, jamais un élément qui apparaît.
    @MainActor
    private func jusquaLaValeur(
        _ element: XCUIElement, _ valeur: (condition: String, dite: String), file: StaticString, line: UInt,
        geste: () -> Void
    ) {
        let (condition, dite) = valeur
        geste()
        for reprise in 1...Attente.reprises {
            if element.attendre(condition, pendant: Attente.effet) { return }
            tracerReprise("toucher", reprise, element, dite)
            geste()
        }
        XCTAssertTrue(
            element.attendre(condition),
            "toucher de \(element) sans effet : \(dite) attendue, « \(element.value ?? "?") » lue, "
                + "retenu : \(element.isSelected)",
            file: file, line: line)
    }

    /// DÉPLIER un en-tête posé par `.depliage(…)` (#384) : le toucher, puis attendre son ÉTAT —
    /// sa valeur d'accessibilité, « déplié » (ou « dépliée »). Un toucher perdu sous charge ne
    /// change pas l'état (PrestatairesUITests sur #383 : l'exercice touché, jamais ouvert) : il
    /// est rejoué au plus `Attente.reprises` fois, chaque reprise au journal, et seulement à état
    /// inchangé — un dépliage touché deux fois se refermerait. Déjà déplié : rien n'est touché.
    @MainActor
    func deplier(_ entete: XCUIElement, essais: Int = 10, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(entete.apparait(), "à déplier : \(entete) absent", file: file, line: line)
        let deplie = (condition: "value BEGINSWITH 'dépli'", dite: "la valeur « déplié »")
        toucherJusqua(entete, deplie, essais: essais, file: file, line: line)
    }

    /// REPLIER ce que `deplier` ouvre (#929) : la même attente, sur la valeur « replié » (ou « repliée »).
    @MainActor
    func replier(_ entete: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(entete.apparait(), "à replier : \(entete) absent", file: file, line: line)
        let replie = (condition: "value BEGINSWITH 'repli'", dite: "la valeur « replié »")
        toucherJusqua(entete, replie, essais: 10, file: file, line: line)
    }

    /// RETENIR une pastille qui BASCULE (#681) — le choix des périmètres (`ChoixPerimetres`) : le
    /// toucher, puis attendre son ÉTAT, le trait `isSelected`. Le 17/12/2026 (run 50072337336),
    /// le Toit a été touché sous charge et il est resté libre : la tête lue aussitôt disait
    /// « Bâtiment A ». Le toucher est rejoué comme celui d'un dépliage, à état inchangé seulement,
    /// puisque la pastille touchée deux fois se libère. Déjà retenue : rien n'est touché.
    /// `scripts/touchers_onglets.py` refuse un autre toucher de ces pastilles (`BASCULES`).
    @MainActor
    func retenir(_ pastille: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(pastille.apparait(), "à retenir : \(pastille) absente", file: file, line: line)
        let retenue = (condition: "isSelected == true", dite: "l'état « retenue »")
        toucherJusqua(pastille, retenue, essais: 10, file: file, line: line)
    }

    /// BASCULER un bouton qui DIT son état par son libellé (#708) — « Tout sélectionner » des
    /// notifications devient « Tout désélectionner ». Le 19/12/2026 (main 54c91c1, Interface 6/6),
    /// il a été touché sous charge et la sélection est restée vide : « Supprimer » n'a jamais dit
    /// « (520) ». Le toucher est rejoué comme celui d'un dépliage, à libellé inchangé seulement,
    /// puisque touché deux fois il désélectionne tout. Déjà au libellé voulu : rien n'est touché.
    @MainActor
    func basculerAuLibelle(
        _ bouton: XCUIElement, vers libelle: String, file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertTrue(bouton.apparait(), "à basculer : \(bouton) absent", file: file, line: line)
        let dit = (condition: "label == '\(libelle)'", dite: "le libellé « \(libelle) »")
        toucherJusqua(bouton, dit, essais: 10, file: file, line: line)
    }

    /// TOUCHER un bouton que son propre effet RETIRE (#788) — « Tout marquer lu » s'en va dès que plus
    /// rien n'attend —, jusqu'à sa DISPARITION. Le 24/12/2026 (run 51577868927), il a été touché au
    /// sortir de 18 s de gel et il est resté. `toucher(_:jusqua:)` attend un élément qui apparaît :
    /// ici rien n'apparaît. Rejoué au plus `Attente.reprises` fois, chaque reprise au journal, et
    /// seulement tant que le bouton est là. Pour un geste idempotent, jamais pour un envoi.
    @MainActor
    func toucherJusquaDisparition(_ bouton: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        toucher(bouton, file: file, line: line)
        for reprise in 1...Attente.reprises {
            guard bouton.demeure(Attente.effet), bouton.exists else { return }
            tracerReprise("toucher", reprise, bouton, "sa disparition")
            toucher(bouton, file: file, line: line)
        }
        XCTAssertTrue(
            bouton.disparait(),
            "toucher de \(bouton) sans effet : il est encore là — arbre à l'échec :\n\(debugDescription)",
            file: file, line: line)
    }

    /// Le toucher commun de `element`, jusqu'à l'état `etat` (`jusquaLaValeur`) — rien n'est
    /// touché s'il y est déjà : un geste qui n'est pas idempotent se déferait.
    @MainActor
    private func toucherJusqua(
        _ element: XCUIElement, _ etat: (condition: String, dite: String), essais: Int, file: StaticString,
        line: UInt
    ) {
        if NSPredicate(format: etat.condition).evaluate(with: element) { return }
        jusquaLaValeur(element, etat, file: file, line: line) {
            toucher(element, essais: essais, file: file, line: line)
        }
    }
}

extension XCUIApplication {
    /// Où toucher `barre` sans rien y déclencher : son milieu, sinon le premier point libre de tout bouton. Sur
    /// l'iPhone Duo fermé, le milieu est la pastille « où suis-je » ; le bord gauche, « Retour » ou « Annuler ».
    /// `nil` : rien n'est libre, rien ne se touche.
    @MainActor
    func pointLibre(_ barre: XCUIElement) -> XCUICoordinate? {
        let cadre: CGRect = barre.frame
        let boutons: [CGRect] = barre.buttons.allElementsBoundByIndex.map(\.frame)
        let parts: [CGFloat] = [0.5, 0.05, 0.3, 0.7, 0.95]
        let libre: CGFloat? = parts.first { (part: CGFloat) -> Bool in
            let point = CGPoint(x: cadre.minX + cadre.width * part, y: cadre.midY)
            return !boutons.contains { $0.contains(point) }
        }
        return libre.map { barre.coordinate(withNormalizedOffset: CGVector(dx: $0, dy: 0.5)) }
    }

    /// Le toucher PRÈS DU BORD DROIT de l'écran, sur la partie visible d'une pastille qui en dépasse (#888) : ce
    /// que fait le doigt, et que `toucher`, qui vise le centre du visible, ne prouve pas. La précondition le dit :
    /// la pastille doit être à cheval sur ce point.
    @MainActor
    func toucherAuBord(
        _ pastille: XCUIElement, jusqua effet: XCUIElement, file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertTrue(pastille.apparait(), "à toucher au bord : \(pastille) absent", file: file, line: line)
        immobile(pastille)
        let cadre = pastille.frame, x = windows.firstMatch.frame.maxX - 8
        XCTAssertTrue(cadre.minX < x && cadre.maxX > x, "à cheval sur le bord : \(cadre)", file: file, line: line)
        jusqua(effet, ("toucher au bord", pastille), file: file, line: line) {
            coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: cadre.midY)).tap()
        }
    }
}
