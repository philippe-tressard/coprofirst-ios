// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

// Les gestes des tests d'interface (#611, sortis d'Attente.swift) : défiler, toucher, balayer —
// le point commun de chaque toucher, comme `Attente` l'est de chaque attente. tvOS n'en a aucun
// (ni `tap()` ni défilement au doigt) : l'Apple TV ne compile pas ce fichier (`project.yml`).
extension XCUIApplication {
    /// L'élément amené à l'écran, touchable : par PETITS défilements (un quart d'écran), vers
    /// le bas du contenu d'abord, puis vers le haut s'il a été dépassé. Un balayage plein
    /// sautait une ligne d'un `Form`, qui ne crée pas ses lignes hors de l'écran — surtout
    /// clavier ouvert (AffairesUITests rouge en CI le 12/11/2026). Les gestes se font dans
    /// le haut de l'écran, au-dessus d'un clavier. `false` s'il n'existe pas à l'issue.
    ///
    /// `pourLire` : un élément qu'on LIT (un texte) s'arrête dès qu'il existe à l'écran. Sous
    /// iOS 26.5, un texte statique d'une feuille n'est jamais `isHittable` : exiger qu'il le
    /// soit faisait faire à la boucle ses 2 × `essais` défilements avant de rendre `true` —
    /// 750 s au lieu de 78 pour `SuppressionCompteUITests`, et le lot 2 de la CI au-delà de
    /// son plafond de 70 min (15/11/2026).
    @discardableResult
    func amener(_ element: XCUIElement, essais: Int = 10, pourLire: Bool = false) -> Bool {
        let fenetre = windows.firstMatch
        return amener(element, essais: essais) {
            pourLire ? element.frame.intersects(fenetre.frame) : element.isHittable
        }
    }

    /// `amener`, jusqu'à ce que l'élément soit tout entier AU-DESSUS de `borne` (le haut d'une
    /// barre du bas). Sous iOS 26.5, la barre `.bottomBar` d'un écran n'est pas exposée comme
    /// `Toolbar` (des `Other` seuls) : `zoneUtile` ne la voit pas, `isHittable` la traverse, et
    /// le toucher d'un « ⋯ » passé sous son verre ne l'ouvrait pas (#211). La borne se nomme
    /// donc par un bouton de la barre, que le test connaît. Le défilement est un BALAYAGE lent,
    /// pas l'appui-glisser d'`amener` : sous iOS 26.5, celui-ci partait sur un texte sélectionnable
    /// de la fiche (`textSelection`) et la page ne bougeait pas (vidéo du xcresult, #211) — le
    /// geste de `HistoriqueUITests` sur le même écran.
    @discardableResult
    func amener(_ element: XCUIElement, auDessusDe borne: XCUIElement, essais: Int = 8) -> Bool {
        let arrive = { !borne.exists || element.frame.maxY + 8 <= borne.frame.minY }
        _ = element.sonde()
        Attente.repeter(auPlus: essais, tantQue: !(element.exists && arrive())) { swipeUp(velocity: .slow) }
        return element.exists && arrive()
    }

    /// L'élément amené tout entier SOUS `barre`, une barre de navigation du HAUT, et, clavier ouvert,
    /// au-dessus de ce que le clavier couvre (#499). `zoneUtile` ne retire pas la barre du haut, et
    /// `isHittable` dit touchable un centre passé dessous : le toucher partait sur la barre, sans effet.
    /// - #498 (main 55b37b2) : la vignette `panne` de « Nouveau dossier », en y 86,7, sous la barre
    ///   qui va de 78 à 132.
    /// - PR #707 et #714 : la pastille `bat_a` de l'annonce du hall, poussée sous « Espace CS » par le
    ///   glissé qui la sortait du clavier.
    /// Par petits glissés (`Attente.glisseSous`), vers le bas s'il est absent ou sous la barre. `false` sinon.
    @discardableResult
    func amener(_ element: XCUIElement, sous barre: XCUIElement, essais: Int = 8) -> Bool {
        let fenetre = windows.firstMatch
        // Le sens du contenu : +1 descendre, -1 monter, 0 arrivé.
        let sens = { () -> Int in
            guard element.exists else { return 1 }
            if barre.exists, element.frame.minY < barre.frame.maxY { return 1 }
            if let couvert = self.couvertParLeClavier(), element.frame.maxY > couvert.minY { return -1 }
            return 0
        }
        Attente.repeter(auPlus: essais, tantQue: sens() != 0) {
            let (depart, arrivee) = Attente.glisseSous(
                barre.exists ? barre.frame : nil, sens: sens(), present: element.exists, fenetre: fenetre.frame)
            fenetre.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: depart)).press(
                forDuration: 0.05, thenDragTo: fenetre.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: arrivee)))
        }
        return sens() == 0
    }

    /// `amener`, arrivé quand `arrive` le dit (l'élément existe en plus).
    @discardableResult
    func amener(_ element: XCUIElement, essais: Int, jusqua arrive: () -> Bool) -> Bool {
        _ = element.sonde()
        let fenetre = windows.firstMatch
        // Arrivé dans un sens, l'autre n'est pas tenté : `repeter` rend `true`.
        let trajet = Attente.defilement(element.exists ? element.frame : nil, fenetre: fenetre.frame, essais: essais)
        for (depart, arrivee) in trajet.remonte ? [(0.25, 0.5), (0.5, 0.25)] : [(0.5, 0.25), (0.25, 0.5)] {
            let atteint = Attente.repeter(auPlus: trajet.glisses, tantQue: !(element.exists && arrive())) {
                let vers = fenetre.coordinate(withNormalizedOffset: CGVector(dx: trajet.colonne, dy: arrivee))
                fenetre.coordinate(withNormalizedOffset: CGVector(dx: trajet.colonne, dy: depart))
                    .press(forDuration: 0.05, thenDragTo: vers)
            }
            if atteint { break }
        }
        return element.exists
    }

    /// L'élément d'une rangée qui défile de côté (la barre d'onglets d'une page, #295), amené
    /// dans la fenêtre par de petits glissés horizontaux SUR SA RANGÉE, à sa hauteur : `amener`
    /// fait défiler la page de haut en bas et n'y arrive jamais. « Dans la fenêtre » se lit sur
    /// le cadre, jamais par `isHittable` (refusé sous iOS 26.5, #242). `false` sinon.
    ///
    /// `rangee` : une ligne qui ne se CRÉE qu'en approchant (une carte d'une colonne de kanban,
    /// à droite) n'existe pas encore — on glisse alors vers la droite du contenu, à la hauteur
    /// de `rangee`, jusqu'à ce qu'elle existe dans la fenêtre.
    ///
    /// `bornee` : la rangée qui le CLIPPE (#515) — « arrivé » se lit alors sur elle, pas sur la
    /// fenêtre : un onglet dans la fenêtre peut encore dépasser de sa rangée.
    @discardableResult
    func amenerDansSaRangee(
        _ element: XCUIElement, par rangee: XCUIElement? = nil, bornee: XCUIElement? = nil, essais: Int = 6
    ) -> Bool {
        guard (rangee ?? element).apparait() else { return false }
        let fenetre = windows.firstMatch
        let origine = fenetre.coordinate(withNormalizedOffset: .zero)
        let arrive = {
            element.exists
                && Attente.entier(element.frame, dans: bornee?.frame ?? fenetre.frame, fenetre: fenetre.frame)
        }
        let glisses = Attente.glisses(
            element.exists ? element.frame : nil, dans: bornee?.frame ?? fenetre.frame, fenetre: fenetre.frame,
            essais: essais)
        Attente.repeter(auPlus: glisses, tantQue: !arrive()) {
            let repere = element.exists ? element : (rangee ?? element)
            let hauteur = repere.frame.midY - fenetre.frame.minY
            let largeur = fenetre.frame.width
            let dx = Attente.glisse(
                element.exists ? element.frame : nil, dans: bornee?.frame ?? fenetre.frame, fenetre: fenetre.frame)
            let depart = origine.withOffset(CGVector(dx: (largeur - dx) / 2, dy: hauteur))
            let arrivee = origine.withOffset(CGVector(dx: (largeur + dx) / 2, dy: hauteur))
            if abs(dx) < largeur / 2 {
                // Court et PRÉCIS : lent, tenu à la fin — aucun élan ne le prolonge au-delà.
                depart.press(forDuration: 0.05, thenDragTo: arrivee, withVelocity: 200, thenHoldForDuration: 0.2)
            } else {
                depart.press(forDuration: 0.05, thenDragTo: arrivee)
            }
        }
        return arrive()
    }

    /// La rangée qui défile et porte `element` : la plus petite vue défilante qui le contient
    /// (`BarreOnglets`, `RangeeChoisie`, un sélecteur de mode). `nil` hors d'une rangée.
    fileprivate func rangeeDe(_ element: XCUIElement) -> XCUIElement? {
        guard !element.identifier.isEmpty else { return nil }
        return scrollViews.containing(.any, identifier: element.identifier).allElementsBoundByIndex
            .filter { $0.frame.height < frame.height / 2 }
            .min { $0.frame.width * $0.frame.height < $1.frame.width * $1.frame.height }
    }

    /// L'élément est-il hors de la fenêtre DE CÔTÉ seulement (à sa hauteur, mais à gauche ou à
    /// droite) ? Un onglet d'une rangée qui défile de côté : seul un glissé horizontal l'amène.
    fileprivate func deCote(_ element: XCUIElement) -> Bool {
        let fenetre = windows.firstMatch.frame, cadre = element.frame
        return cadre.minY >= fenetre.minY && cadre.maxY <= fenetre.maxY
            && (cadre.maxX > fenetre.maxX || cadre.minX < fenetre.minX)
    }
}

extension XCUIApplication {
    /// Le SEUL toucher des tests (#217, comme `toucher()` de coprofirst-android#126) : un
    /// `tap()` envoyé trop tôt part sur un élément pas encore touchable — une feuille qui
    /// monte encore, un bouton sous le clavier, un onglet hors du cadre — et ne fait rien,
    /// sans erreur : le test échouait plus loin, sur l'effet absent (4 occurrences en CI sous
    /// iOS 26.5). Ici, dans l'ordre : l'élément existe ; s'il est sous le clavier, le clavier
    /// se ferme ; il ne bouge plus ; il est À L'ÉCRAN de lui-même (`visible`, le temps d'une
    /// sonde : une feuille qui finit de monter) ; sinon seulement, il y est amené par
    /// défilement (borné en `essais`). Faire défiler d'emblée un bouton de barre de feuille
    /// pas encore posé tirait la feuille vers le bas et la FERMAIT : le bouton disparaissait
    /// (SuppressionCompteUITests, 350 s). Il ne bouge plus ; il est touché au centre de sa
    /// partie visible. L'EFFET se vérifie ensuite par le test.
    ///
    /// Jamais `isHittable` ici : sous iOS 26.5, un bouton de la barre d'onglets ou d'un menu
    /// n'a pas de point d'activation, et DEMANDER s'il est touchable fait échouer le test
    /// (« Failed to determine hittability », #242 en CI). « À l'écran » se lit sur son cadre,
    /// et le toucher part d'une coordonnée : rien ne demande le point d'activation.
    ///
    /// Une ligne qu'une liste ne CRÉE qu'au défilement (sous le pli, au très grand texte)
    /// n'existe pas encore : l'appelant l'amène d'abord (`amener`), puis la touche. `toucher`
    /// ne fait pas défiler pour attendre un élément qui tarde — ce défilement fermait les
    /// feuilles. `scripts/verifier-touchers.sh` tient le plafond des `tap()` directs, qui ne
    /// fait que baisser.
    ///
    /// Un CHAMP de saisie touché doit prendre le focus du clavier : sinon le toucher s'est perdu
    /// (main ab11792, ConnexionUITests : l'app occupée 7 s après le toucher du mot de passe, puis
    /// « Neither element nor any descendant has keyboard focus » à la saisie). Il est rejoué, au
    /// plus `Attente.reprises` fois, et chaque reprise s'écrit au journal — toucher un champ qui
    /// a déjà le focus n'y change rien.
    @MainActor
    func toucher(_ element: XCUIElement, essais: Int = 10, file: StaticString = #filePath, line: UInt = #line) {
        // Le type se lit AVANT le toucher : un bouton qui ferme sa feuille n'existe plus après.
        let present = element.apparait()
        guard !refuserUnInterrupteur(element, present, file: file, line: line) else { return }
        let saisie = present && Self.saisies.contains(element.elementType)
        toucherUneFois(element, essais: essais, file: file, line: line)
        guard saisie else { return }
        for reprise in 1...Attente.reprises {
            if element.attendre(Attente.focus, pendant: Attente.effet) { return }
            // Les cadres au journal : le prochain rouge se lit sans le rejouer (#699).
            let clavier = keyboards.firstMatch.exists ? "\(keyboards.firstMatch.frame)" : "absent"
            let cadres = "champ \(element.frame), clavier \(clavier)"
            tracerReprise("toucher", reprise, element, "le focus du clavier ; \(cadres)")
            toucherUneFois(element, essais: essais, file: file, line: line)
        }
        XCTAssertTrue(
            element.attendre(Attente.focus),
            "toucher de \(element) \(Attente.reprises + 1) fois, sans le focus du clavier",
            file: file, line: line)
    }

    /// Les champs de saisie : un toucher leur donne le focus du clavier.
    private static let saisies: Set<XCUIElement.ElementType> = [.textField, .secureTextField, .searchField, .textView]

    /// Le toucher lui-même, sans la vérification du focus (`toucher`).
    @MainActor
    func toucherUneFois(_ element: XCUIElement, essais: Int, file: StaticString, line: UInt) {
        XCTAssertTrue(element.apparait(), "à toucher : \(element) absent", file: file, line: line)
        if let couvert = couvertParLeClavier(), !dansLeClavier(element, couvert),
           element.frame.intersects(couvert), navigationBars.firstMatch.exists {
            // Le titre de la barre de navigation : une zone neutre, hors du clavier, qui ne valide rien.
            // Il ne le ferme pas partout (l'Espace CS, #379) : l'attente est bornée, et un clavier
            // resté ouvert laisse au champ sa partie visible AU-DESSUS de ce qu'il couvre (`zoneUtile`).
            navigationBars.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            if !keyboards.firstMatch.waitForNonExistence(timeout: Attente.effet) {
                print("clavier resté ouvert après la barre de navigation : \(element.identifier) touché au-dessus")
            }
        }
        immobile(element)
        // Lu UNE fois s'il est visible du premier coup ; sinon relu, une fois l'élément arrêté (#780).
        var point = visible(element)
        if point == nil {
            if visible(element, pendant: Attente.sonde) == nil {
                // Hors de l'écran sur le côté (un onglet d'une rangée, #183) : glissés horizontaux.
                if deCote(element) {
                    amenerDansSaRangee(element, essais: essais)
                } else {
                    amener(element, essais: essais) { visible(element) != nil }
                }
            }
            immobile(element)
            point = visible(element)
        }
        guard let point else {
            XCTFail("à toucher : \(element) hors de l'écran (\(element.frame) dans \(frame))", file: file, line: line)
            return
        }
        // Par une coordonnée, TOUJOURS — son centre, ou le centre de sa partie visible s'il dépasse
        // (un onglet d'une rangée qui défile). Jamais `element.tap()` : il demande le point
        // d'activation, et un « Not hittable » arrête le test sans reprise possible. Main 212cabd
        // (#699) : la reprise du focus d'un mot de passe, déjà focalisé, y est tombée — {-1, -1}.
        element.coordinate(withNormalizedOffset: point).tap()
    }

    /// Le toucher JUSQU'À L'EFFET (#282, #183) : `toucher`, puis l'attente de `effet` (un
    /// élément qui doit apparaître). Sous charge, un toucher synthétisé peut se perdre : il
    /// est rejoué, au plus `Attente.reprises` fois, et CHAQUE reprise s'écrit au journal
    /// (« ↻ reprise du toucher n/N : … »), que `scripts/bilan_tests_ui.py` déclare au résumé
    /// et en annotation — une reprise muette masquerait un vrai toucher sans réponse.
    ///
    /// Pour un toucher IDEMPOTENT seulement (ouvrir une page, un onglet, une feuille) : le
    /// rejouer sur un effet simplement lent ne change rien. Jamais pour un interrupteur, un
    /// dépliage ni un envoi — sauf l'« Enregistrer » d'une feuille VÉRIFIÉE, nommée dans `POINTS_COMMUNS`
    /// (`BoutonsFeuille` le retire pendant l'envoi, la feuille se ferme au succès : #685).
    @MainActor
    func toucher(
        _ element: XCUIElement, jusqua effet: XCUIElement, essais: Int = 10, file: StaticString = #filePath,
        line: UInt = #line
    ) {
        jusqua(effet, ("toucher", element), file: file, line: line) {
            toucher(element, essais: essais, file: file, line: line)
        }
    }

    /// Le toucher d'un ONGLET (#340) : la barre, remontée jusqu'à lui s'il est caché au-dessus
    /// (une page défilée), puis `toucher(_:jusqua:)` — par défaut jusqu'à l'onglet RETENU (le
    /// trait `isSelected` que posent les rangées d'onglets de l'app : `RangeeChoisie`, la
    /// Communauté), sinon jusqu'à ce que l'onglet montre d'abord. Un onglet ne se touche que par
    /// ici ou par `toucher(_:jusqua:)` : `scripts/touchers_onglets.py` refuse un `tap()`, un
    /// `toucher` sans effet et un `toucherAuDessin` sur un onglet.
    @MainActor
    func toucherLOnglet(
        _ onglet: XCUIElement, jusqua effet: XCUIElement? = nil, file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertTrue(onglet.apparait(), "à toucher : l'onglet \(onglet) absent", file: file, line: line)
        // De côté, `toucher` fait glisser la rangée ; au-dessus (la page a défilé), on la remonte.
        Attente.repeter(auPlus: 6, tantQue: !onglet.isHittable && !deCote(onglet)) { swipeDown() }
        // ENTIER dans sa rangée (#515) : à demi hors d'elle, il est « visible » dans la fenêtre, et
        // le centre de cette partie tombait HORS de la rangée (PR #513 : x 385, rangée jusqu'à 382).
        if let rangee = rangeeDe(onglet), !Attente.entier(onglet.frame, dans: rangee.frame, fenetre: frame) {
            amenerDansSaRangee(onglet, bornee: rangee)
            XCTAssertTrue(
                Attente.entier(onglet.frame, dans: rangee.frame, fenetre: frame),
                "l'onglet \(onglet.identifier) (\(onglet.frame)) dépasse de sa rangée (\(rangee.frame))",
                file: file, line: line)
        }
        let retenu = descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == %@ AND isSelected == true", onglet.identifier)).firstMatch
        toucher(onglet, jusqua: effet ?? retenu, file: file, line: line)
    }

    /// Le balayage vers la gauche d'une ligne JUSQU'À L'EFFET : ses actions révélées (supprimer,
    /// signaler). Un `swipeLeft()` se perd sous charge comme un toucher (#183) : il est rejoué
    /// et chaque reprise s'écrit au journal, comme celles de `toucher(_:jusqua:)`. Idempotent :
    /// balayer une ligne déjà ouverte la laisse ouverte.
    @MainActor
    func balayer(
        _ element: XCUIElement, jusqua effet: XCUIElement, file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertTrue(element.apparait(), "à balayer : \(element) absent", file: file, line: line)
        jusqua(effet, ("balayage", element), file: file, line: line) { element.swipeLeft() }
    }

    /// `geste`, puis l'attente de `effet`, rejoué au plus `Attente.reprises` fois — chaque reprise
    /// au journal (« ↻ reprise du toucher n/N : … », ou du balayage), lue par `scripts/bilan_tests_ui.py`.
    ///
    /// Rejoué TANT QUE l'élément touché existe : disparu, le geste a porté (la page a changé) et
    /// l'effet tarde seulement — le rejouer finirait sur « absent » et ferait d'une page lente un
    /// rouge. L'échec écrit l'arbre : il dit lequel des deux, geste perdu ou page jamais parue
    /// (main 413580b, deux gestes de navigation sans effet et sans trace, #183).
    @MainActor
    func jusqua(
        _ effet: XCUIElement, _ quoi: (nom: String, element: XCUIElement), file: StaticString, line: UInt,
        geste: () -> Void
    ) {
        let (nom, element) = quoi
        geste()
        for reprise in 1...Attente.reprises {
            if effet.waitForExistence(timeout: Attente.effet) { return }
            guard element.exists else { break }
            tracerReprise(nom, reprise, element, "\(effet)")
            geste()
        }
        XCTAssertTrue(
            effet.apparait(),
            "\(nom) de \(element) sans effet (\(effet)) — arbre à l'échec :\n\(debugDescription)",
            file: file, line: line)
    }

    /// La trace d'une reprise, au journal et dans le rapport (« ↻ reprise du toucher n/N : … »),
    /// que `scripts/bilan_tests_ui.py` déclare au résumé : une reprise muette masquerait un défaut.
    @MainActor
    func tracerReprise(_ nom: String, _ reprise: Int, _ element: XCUIElement, _ effet: String) {
        let trace = "↻ reprise du \(nom) \(reprise)/\(Attente.reprises) : \(element) sans effet "
            + "(\(effet)) en \(Int(Attente.effet)) s (#282)"
        print(trace)
        XCTContext.runActivity(named: trace) { _ in }
    }

    /// Un toucher LÀ OÙ l'élément est dessiné, comme un doigt — sans le défilement
    /// qu'XCUITest ajoute avant `tap()` sur un élément caché (#47) : une fois son cadre
    /// immobile (le clavier et la mise en page bougeaient encore, #183, ex-#270) et son centre
    /// hors du cadre du clavier ; un bouton qui y RESTE est un défaut de l'app (#47), dit ici.
    /// Le 19/11/2026 (#299, #315, iOS 26.5), « Se connecter » était touché à y = 540 au lieu de
    /// 513 — pas défilé — et rien ne partait. Au poste (iOS 26.5), le défilement le pose 44 pt
    /// AU-DESSUS du cadre du clavier : ce cadre ne dit pas tout ce qui le couvre. Les cadres
    /// s'impriment donc à chaque toucher : le prochain rouge se lit au journal, sans le rejouer.
    @MainActor
    func toucherAuDessin(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.apparait(), "à toucher : \(element) absent", file: file, line: line)
        let clavier = keyboards.firstMatch
        let sousLeClavier = {
            clavier.exists && clavier.frame.contains(CGPoint(x: element.frame.midX, y: element.frame.midY))
        }
        let limite = Date().addingTimeInterval(Attente.plafond)
        repeat { immobile(element) } while sousLeClavier() && Date() < limite
        let cadre = element.frame
        let leClavier = clavier.exists ? "\(clavier.frame)" : "absent"
        print("toucher au dessin : \(element.identifier) \(cadre), clavier \(leClavier)")
        guard !sousLeClavier() else {
            XCTFail("\(element) reste sous le clavier (#47) : \(cadre), clavier \(leClavier)", file: file, line: line)
            return
        }
        coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: cadre.midX, dy: cadre.midY)).tap()
    }

    /// Le point à toucher, en coordonnées relatives à son cadre : le centre de sa PARTIE VISIBLE
    /// dans la zone utile (`zoneUtile`) — son centre (0,5 ; 0,5) s'il y est entier. Pas son propre
    /// centre dès qu'il y entre : un onglet qui déborde à droite (x 339 à 457 sur 402) était
    /// touché à 4 pt du bord, sans effet (AdminUITests, #183). `nil` s'il n'en montre pas assez
    /// (22 pt de côté, ou tout l'élément s'il est plus petit), au plus tard après `duree`
    /// secondes ; rien sous le clavier. Lu sur les cadres seuls (voir `toucher`).
    private func visible(_ element: XCUIElement, pendant duree: TimeInterval = 0) -> CGVector? {
        let limite = Date().addingTimeInterval(duree)
        let zone = zoneUtile(pour: element)
        while true {
            if element.exists {
                let cadre = element.frame
                let vu = cadre.intersection(sousLaBarreDuHaut(zone, de: element, cadre: cadre))
                let centre = CGPoint(x: vu.midX, y: vu.midY)
                let clavier = keyboards.firstMatch
                if !cadre.isEmpty, !vu.isNull, vu.width >= min(22, cadre.width), vu.height >= min(22, cadre.height),
                   !(clavier.exists && clavier.frame.contains(centre)) {
                    return CGVector(
                        dx: (centre.x - cadre.minX) / cadre.width, dy: (centre.y - cadre.minY) / cadre.height)
                }
            }
            if Date() >= limite { return nil }
            _ = XCTWaiter().wait(for: [XCTestExpectation(description: "visible")], timeout: 0.25)
        }
    }

    /// La zone utile : l'écran de l'app (son cadre : `windows.firstMatch` peut être une autre
    /// fenêtre), moins les barres du BAS, sauf pour leurs propres boutons — leur appartenance
    /// (`Attente.porte`), jamais leur cadre (#590). Une ligne passée DERRIÈRE l'une d'elles
    /// n'est pas à l'écran : le toucher partait sur la barre.
    /// - la barre d'onglets (DelegationsCSUITests, très grand texte ; « Retirer l'avis » ENTIER
    ///   derrière la barre flottante, dans son cadre, ouvrait l'onglet Résidence, #590) — quand
    ///   elle est au premier plan : un de ses onglets se touche ; sous une feuille (la cloche),
    ///   aucun, et elle ne cache rien (`Attente.masque`) ;
    /// - la barre de gestes d'un écran (`.bottomBar`, le bandeau d'une affaire) : le « ⋯ » d'un
    ///   message passait sous elle, et le toucher archivait l'affaire (#211). XCUITest lui donne
    ///   TOUT l'écran pour cadre (iOS 26 et 27) : son bord se lit sur ses boutons du bas ;
    /// - le clavier ouvert, barre des prédictions comprise (`couvertParLeClavier`), sauf pour ce
    ///   qui est DANS le clavier (ses touches, son retour).
    /// Et, sur une fenêtre large, dans la liste qui porte l'élément (`dansSaListe`, #776).
    private func zoneUtile(pour element: XCUIElement) -> CGRect {
        var zone = dansSaListe(element)
        if let couvert = couvertParLeClavier(), !dansLeClavier(element, couvert) {
            zone.size.height = max(0, min(zone.maxY, couvert.minY) - zone.minY)
        }
        let onglets = tabBars.firstMatch
        if onglets.exists, Attente.masque(
            element.frame, barre: onglets.frame, auPremierPlan: { onglets.buttons.firstMatch.isHittable },
            membre: { porte(onglets, element) }) {
            zone.size.height = max(0, min(zone.maxY, onglets.frame.minY) - zone.minY)
        }
        let gestes = toolbars.firstMatch
        if gestes.exists, !gestes.buttons.matching(identifier: element.identifier).firstMatch.exists {
            let hauts = gestes.buttons.allElementsBoundByIndex.map(\.frame.minY).filter { $0 > zone.midY }
            if let haut = hauts.min() { zone.size.height = max(0, min(zone.maxY, haut) - zone.minY) }
        }
        return zone
    }

    /// L'écran, réduit à la vue qui défile et porte `element` quand la fenêtre est large : sur l'iPad, une
    /// feuille s'arrête avant le bas de l'écran, et une rangée à cheval sur son bord garde un cadre qui en
    /// sort. Le centre du × d'un prestataire tombait à côté : la feuille se fermait sans rien retirer (#776).
    /// Sur l'iPhone, elle descend jusqu'en bas : rien de plus à lire. Ailleurs, DEUX instantanés : neuf
    /// requêtes à la place, et l'échantillon iPad prenait 14 min de plus (#780).
    private func dansSaListe(_ element: XCUIElement) -> CGRect {
        let ecran = frame
        guard ecran.width >= Attente.fenetreLarge, let vu = try? element.snapshot(), !vu.identifier.isEmpty,
              let arbre = try? snapshot(), let liste = Self.liste(portant: vu, dans: arbre) else { return ecran }
        return ecran.intersection(liste)
    }

    /// Le cadre de la vue qui défile au-dessus de `vu` dans `arbre` : la sienne, pas celle d'un homonyme
    /// (l'autre colonne, l'écran sous la feuille) — même identifiant ET même cadre. `nil` : aucune.
    private static func liste(
        portant vu: XCUIElementSnapshot, dans arbre: XCUIElementSnapshot, sous liste: CGRect? = nil
    ) -> CGRect? {
        if let liste, arbre.identifier == vu.identifier, Attente.memeCadre(arbre.frame, vu.frame) { return liste }
        let defile = [.collectionView, .scrollView, .table].contains(arbre.elementType)
        let laSienne = liste ?? (defile ? arbre.frame : nil)
        for enfant in arbre.children {
            if let trouvee = Self.liste(portant: vu, dans: enfant, sous: laSienne) { return trouvee }
        }
        return nil
    }

    /// `element` est-il porté par le clavier ouvert (`Attente.porte`, #590) : une touche, son
    /// retour, ou ce qui est AU-DESSUS de ses touches dans ce qu'il couvre — les prédictions, la
    /// barre d'outils du clavier (`.toolbar(placement: .keyboard)`), qui ne descendent pas de lui ?
    private func dansLeClavier(_ element: XCUIElement, _ couvert: CGRect) -> Bool {
        Attente.porte(element.frame, barre: couvert) {
            element.elementType == .key || element.frame.maxY <= keyboards.firstMatch.frame.minY
                || porte(keyboards.firstMatch, element)
        }
    }

    /// `element` est-il l'un des éléments de `barre` ? Par son identifiant, sinon par son
    /// libellé (les onglets n'ont que le leur), et au MÊME cadre : un bouton du contenu qui porte
    /// le nom d'un onglet n'en est pas un. Sans l'un ni l'autre, rien ne le désigne : non.
    func porte(_ barre: XCUIElement, _ element: XCUIElement) -> Bool {
        let identifiant = element.identifier, libelle = element.label
        guard !(identifiant.isEmpty && libelle.isEmpty) else { return false }
        let critere = identifiant.isEmpty
            ? NSPredicate(format: "label == %@", libelle) : NSPredicate(format: "identifier == %@", identifiant)
        let trouve = barre.descendants(matching: .any).matching(critere).firstMatch
        return trouve.exists && Attente.memeCadre(trouve.frame, element.frame)
    }

    /// Ce que le clavier ouvert couvre, `nil` s'il est fermé : de la barre des prédictions de
    /// saisie (`SystemInputAssistantView`) au bas de l'écran. Le cadre du clavier
    /// (`keyboards.firstMatch.frame`) ne la compte pas : un champ dont le centre était à 32 pt
    /// AU-DESSUS de ce cadre tombait sous elle, touché trois fois sans prendre le focus (#379 ;
    /// iOS 27.2, prédictions à y 546, clavier annoncé à y 590). Sans barre des prédictions (le
    /// clavier d'un champ qui la refuse), le cadre du clavier seul.
    private func couvertParLeClavier() -> CGRect? {
        let clavier = keyboards.firstMatch
        guard clavier.exists else { return nil }
        var haut = clavier.frame.minY
        let predictions = descendants(matching: .any).matching(identifier: "SystemInputAssistantView").firstMatch
        if predictions.exists, !predictions.frame.isEmpty { haut = min(haut, predictions.frame.minY) }
        return CGRect(x: frame.minX, y: haut, width: frame.width, height: max(0, frame.maxY - haut))
    }

    /// Attend que l'élément ne bouge plus : deux cadres égaux à un quart de seconde d'écart
    /// (la fin d'une animation de feuille ou d'un défilement), au plus `essais` fois.
    func immobile(_ element: XCUIElement, essais: Int = 8) {
        var avant = element.frame
        for _ in 0..<essais {
            _ = XCTWaiter().wait(for: [XCTestExpectation(description: "immobile")], timeout: 0.25)
            let apres = element.frame
            if apres == avant { return }
            avant = apres
        }
    }
}
