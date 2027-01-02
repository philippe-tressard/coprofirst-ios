// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// Le point d'attente commun des tests d'interface (#98, #123) : on attend un ÉTAT,
/// jamais une durée.
enum Attente {
    /// Le plafond, large exprès. Sur un runner chargé, une requête d'accessibilité met
    /// 1 à 2 s et une seule évaluation peut manger un délai de 3 s (#123) ; le détail
    /// d'une affaire y est arrivé jusqu'à 12 s après le toucher (#98). L'attente rend
    /// la main dès que l'état est là : un plafond large ne ralentit pas un test vert,
    /// il ne coûte qu'à un test rouge.
    static let plafond: TimeInterval = 30

    /// `cadre` est-il ENTIER dans `bornes`, elles-mêmes vues dans la fenêtre (#515) ? Une rangée
    /// qui défile clippe ses onglets : la fenêtre seule ne le dit pas.
    static func entier(_ cadre: CGRect, dans bornes: CGRect, fenetre: CGRect) -> Bool {
        !cadre.isEmpty && bornes.intersection(fenetre).contains(cadre)
    }

    /// Le glissé du doigt, en points, qui amène `cadre` dans `bornes` (négatif : vers la gauche,
    /// le contenu suit) : le bord DÉPASSÉ, plus une marge (PR #517 : un sens lu sur `minX > milieu`,
    /// puis une demi-fenêtre pour 9 pt l'éloignaient). Absent ou loin : `pleinGlisse`.
    static func glisse(_ cadre: CGRect?, dans bornes: CGRect, fenetre: CGRect) -> CGFloat {
        let vue = bornes.intersection(fenetre), marge: CGFloat = 24
        let plein = pleinGlisse(dans: bornes, fenetre: fenetre)
        guard let cadre, !cadre.isEmpty else { return -plein }
        if cadre.maxX > vue.maxX { return -min(cadre.maxX - vue.maxX + marge, plein) }
        if cadre.minX < vue.minX { return min(vue.minX - cadre.minX + marge, plein) }
        return 0
    }

    /// Le plus long glissé : une demi-fenêtre, sans sortir d'une rangée plus étroite — au carnet de l'iPhone pliable,
    /// la rangée tient dans la page de gauche, et le doigt glissait sur celle de droite (#913).
    static func pleinGlisse(dans bornes: CGRect, fenetre: CGRect) -> CGFloat {
        let vue = bornes.intersection(fenetre)
        return vue.isEmpty ? fenetre.width / 2 : min(fenetre.width / 2, vue.width * 0.6)
    }

    /// Combien de glissés pour l'amener : au plus `essais`, davantage quand la rangée est plus longue que ce
    /// qu'ils parcourent — au très grand texte, l'onglet Fiches restait à 1 382 points après six glissés (#765).
    static func glisses(_ cadre: CGRect?, dans bornes: CGRect, fenetre: CGRect, essais: Int) -> Int {
        guard let cadre, !cadre.isEmpty, fenetre.width > 0 else { return essais }
        let vue = bornes.intersection(fenetre)
        let ecart = max(cadre.maxX - vue.maxX, vue.minX - cadre.minX, 0)
        return max(essais, Int((ecart / pleinGlisse(dans: bornes, fenetre: fenetre)).rounded(.up)) + 2)
    }

    /// Le défilement qui amène un élément : son sens, le nombre de glissés, et la part de la largeur où
    /// poser le doigt.
    struct Defilement {
        let remonte: Bool
        let glisses: Int
        let colonne: CGFloat
    }

    /// Par où défiler la page pour amener `cadre`, et combien de glissés d'un quart de fenêtre : vers le haut
    /// d'abord s'il est au-dessus, davantage qu'`essais` s'il est plus loin — au très grand texte, un bail du
    /// bas de page restait à 4 909 points après dix glissés, et un geste du haut à -605 (#765, #767).
    /// Sur une fenêtre large, un élément tout entier à gauche du milieu est dans la colonne de gauche : posé
    /// au milieu, le doigt tombait dans celle de la fiche, et la liste ne défilait pas (#819).
    /// `haut` : le bas de la barre qui cache l'élément, quand une le cache. Comparé au haut de la fenêtre, un
    /// champ passé sous la barre d'une feuille était dit « pas au-dessus », et dix glissés l'éloignaient (#499).
    static func defilement(_ cadre: CGRect?, fenetre: CGRect, haut: CGFloat? = nil, essais: Int) -> Defilement {
        guard let cadre, !cadre.isEmpty, fenetre.height > 0 else {
            return Defilement(remonte: false, glisses: essais, colonne: 0.5)
        }
        let haut = max(haut ?? fenetre.minY, fenetre.minY)
        let ecart = max(cadre.maxY - fenetre.maxY, haut - cadre.minY, 0)
        let aGauche = fenetre.width >= fenetreLarge && cadre.maxX < fenetre.midX
        return Defilement(
            remonte: cadre.minY < haut,
            glisses: max(essais, Int((ecart / (fenetre.height / 4)).rounded(.up)) + 2),
            colonne: aGauche ? (cadre.midX - fenetre.minX) / fenetre.width : 0.5)
    }

    /// Le glissé qui amène un élément sous `barre` (`amener(_:sous:)`), en parts de la hauteur de `fenetre` :
    /// `sens` +1, le contenu descend ; -1, il monte. Sur une fenêtre large, une feuille est centrée : ce qui
    /// partait à 0,25 ou 0,3 de la fenêtre partait au-dessus d'elle ou sur sa barre, et rien ne défilait
    /// (#807, iPad Pro 13 pouces). Il part alors sous la barre, et reste court : la feuille ne se ferme pas.
    static func glisseSous(
        _ barre: @autoclosure () -> CGRect?, sens: Int, present: Bool, fenetre: CGRect
    ) -> (depart: CGFloat, arrivee: CGFloat) {
        guard sens > 0 else { return (0.45, 0.3) }
        let depart: CGFloat = present ? 0.3 : 0.25
        guard fenetre.width >= fenetreLarge, let barre = barre() else { return (depart, present ? 0.45 : 0.6) }
        let dessous = max(depart, (barre.maxY + 24) / fenetre.height)
        return (dessous, dessous + 0.15)
    }

    /// Le glissé d'`amener` qui fait DESCENDRE le contenu, et combien. De 0,25 à 0,5 de la fenêtre ; mais une
    /// feuille de l'iPad commence plus bas (y 358 sur 1 376) : parti de 344, au-dessus d'elle, le glissé ne
    /// faisait rien défiler, et l'élément dépassé ne revenait jamais (#499). Il part alors sous sa barre, court
    /// (`glisseSous`), et d'autant plus souvent.
    static func retour(sous barre: @autoclosure () -> CGRect?, fenetre: CGRect, glisses: Int) -> Glisse {
        let enPage = Glisse(depart: 0.25, arrivee: 0.5, fois: glisses)
        guard fenetre.width >= fenetreLarge, let barre = barre(), barre.maxY + 24 > enPage.depart * fenetre.height
        else { return enPage }
        let (depart, arrivee) = glisseSous(barre, sens: 1, present: false, fenetre: fenetre)
        let part = (enPage.arrivee - enPage.depart) / (arrivee - depart)
        return Glisse(depart: depart, arrivee: arrivee, fois: Int((CGFloat(glisses) * part).rounded(.up)))
    }

    /// Un glissé vertical, en parts de la hauteur de la fenêtre, et combien de fois au plus.
    struct Glisse: Equatable {
        let depart: CGFloat
        let arrivee: CGFloat
        let fois: Int
    }

    /// La barre du BAS qui couvre `cadre` (le clavier, la barre d'onglets) PORTE-t-elle
    /// l'élément — une de ses touches, un de ses onglets ? Alors elle ne retranche rien de la
    /// zone utile ; sinon l'élément est caché derrière elle. L'appartenance se LIT (`membre`) :
    /// le cadre ne suffit pas, un bouton passé entier derrière la barre d'onglets flottante y
    /// tenait aussi, et le toucher ouvrait l'onglet du dessus (#590). Le cadre d'abord : hors de
    /// la barre, aucune requête de plus.
    static func porte(_ cadre: CGRect, barre: CGRect, membre: () -> Bool) -> Bool {
        barre.contains(cadre) && membre()
    }

    /// Deux cadres sont-ils le MÊME, à un demi-point près ? Sous iOS 26, un bouton de barre d'outils et
    /// le conteneur qui l'enveloppe diffèrent du seul arrondi du calcul (hauteurs 26,666666666666657 et
    /// 26,66666666666667) : comparé par `==`, le bouton de la barre était dit caché par elle (#499).
    static func memeCadre(_ un: CGRect, _ autre: CGRect) -> Bool {
        abs(un.minX - autre.minX) < 0.5 && abs(un.minY - autre.minY) < 0.5
            && abs(un.width - autre.width) < 0.5 && abs(un.height - autre.height) < 0.5
    }

    /// La barre du bas cache-t-elle `cadre`, et se retranche-t-elle de sa zone utile ? Si
    /// l'élément descend sur elle, qu'elle ne le porte pas, et qu'elle est AU PREMIER PLAN : une
    /// feuille (la cloche) couvre la barre d'onglets, qui reste dans l'arbre — le bouton de la
    /// feuille posé sur son cadre était dit « hors de l'écran » (#590, run 50114143232).
    /// Au-dessus de la barre, aucune requête : la retrancher n'y changerait rien.
    static func masque(_ cadre: CGRect, barre: CGRect, auPremierPlan: () -> Bool, membre: () -> Bool) -> Bool {
        cadre.maxY > barre.minY && !porte(cadre, barre: barre, membre: membre) && auPremierPlan()
    }

    /// `zone` moins la barre dont `boutons` sont les cadres : au-dessus d'elle si elle court au bas de l'écran ;
    /// À CÔTÉ si elle est debout. Sur l'iPhone Duo fermé, iOS range les onglets en colonne, le long du bord :
    /// « Profil », en pleine vue à sa gauche, était dit « hors de l'écran » (#875). Seuls ses boutons de la
    /// moitié basse comptent : ceux du haut sont à une autre barre.
    static func zone(_ zone: CGRect, sansBarre boutons: [CGRect]) -> CGRect {
        let bas = boutons.filter { $0.minY > zone.midY }
        guard let premier = bas.first else { return zone }
        let barre = bas.dropFirst().reduce(premier) { $0.union($1) }
        var libre = zone
        if bas.count == 1 || barre.width >= barre.height {
            libre.size.height = max(0, min(zone.maxY, barre.minY) - zone.minY)
        } else if barre.midX > zone.midX {
            libre.size.width = max(0, min(zone.maxX, barre.minX) - zone.minX)
        } else {
            libre.origin.x = max(zone.minX, barre.maxX)
            libre.size.width = max(0, zone.maxX - libre.minX)
        }
        return libre
    }

    /// La barre de navigation du HAUT cache-t-elle `cadre` (#499) ? S'il commence au-dessus de son bas,
    /// dans sa largeur (l'iPad en montre deux côte à côte), qu'elle ne le porte pas et qu'elle est au
    /// premier plan. Plus bas, aucune requête.
    static func masqueEnHaut(
        _ cadre: CGRect, barre: CGRect, auPremierPlan: () -> Bool, membre: () -> Bool
    ) -> Bool {
        cadre.minY < barre.maxY && (barre.minX..<barre.maxX).contains(cadre.midX)
            && !porte(cadre, barre: barre, membre: membre) && auPremierPlan()
    }

    /// Au-dessus de cette ordonnée, un élément peut être passé sous une barre du haut : une barre
    /// repliée ou celle d'une feuille finit avant ; sur une fenêtre large, une feuille centrée descend.
    static func basDesBarresDuHaut(largeur: CGFloat) -> CGFloat { largeur >= fenetreLarge ? 420 : 200 }

    /// La largeur, en points, d'où une feuille ne remplit plus la fenêtre (l'iPad, le pliable ouvert) :
    /// ses bords comptent alors dans la zone utile (`dansSaListe`, #776). Au-dessus de tout iPhone debout.
    static let fenetreLarge: CGFloat = 600

    /// Le délai d'une SONDE : l'élément est-il déjà là ? Pour ce qui peut légitimement
    /// manquer — une boucle qui fait défiler jusqu'à lui, un chemin facultatif, une
    /// absence à prouver une fois l'écran posé. Jamais pour affirmer une présence :
    /// une sonde qui échoue n'est pas un défaut de l'app (#147).
    static let sonde: TimeInterval = 2

    /// Un tour LENT de l'échauffement (`AAEchauffementUITests`, #808), en secondes : sans gel, les
    /// mêmes gestes prennent de 13 à 22 s sur un runner (`ConnexionUITests`, 18 mesures du 25/12/2026),
    /// 10 au poste ; un gel en ajoute 10 au moins.
    static let tourLent: TimeInterval = 24

    /// Le délai d'un EFFET, avant de reprendre un toucher qui n'a rien fait (`toucher(_:jusqua:)`,
    /// #282) : un écran poussé arrive en 1 à 3 s au poste, jusqu'à 12 s sur un runner chargé
    /// (#98) — une reprise sur un effet seulement lent est sans dommage pour un toucher qui
    /// ouvre une page (le second ne change rien), et la dernière attente est le plafond.
    static let effet: TimeInterval = 10
    /// Au plus deux reprises : au-delà, ce n'est plus un toucher perdu, c'est un défaut.
    static let reprises = 2

    /// Le focus du clavier, attendu d'un champ touché (`toucher`) et avant toute frappe (`Saisie.swift`, #788).
    /// Ici : la montre compile `Gestes.swift`, pas `Saisie.swift`.
    static let focus = "hasKeyboardFocus == true"

    /// Le geste répété TANT QUE `condition` tient, au plus `essais` fois, et ARRÊTÉ dès qu'elle
    /// ne tient plus (#494). La seule boucle de gestes des tests : `for _ in 0..<n where …`
    /// FILTRE les tours sans sortir de la boucle — l'élément arrivé, la condition (une requête
    /// d'accessibilité, 1 à 6 s en CI) se réévaluait à chaque tour restant, jusqu'à 2 × 40 fois
    /// pour rien : ≈ 77 min sur 249 des tests d'interface (main bea1d9c, 01/12/2026), dont 24
    /// des 27,5 de SuppressionCompteUITests. `true` si la condition a cessé de tenir ; `false`,
    /// les essais épuisés (le dernier geste n'est pas vérifié : à l'appelant de le lire).
    @MainActor
    @discardableResult
    static func repeter(
        auPlus essais: Int, tantQue condition: @autoclosure () -> Bool, _ geste: () -> Void
    ) -> Bool {
        for _ in 0..<essais {
            guard condition() else { return true }
            geste()
        }
        return false
    }
}

extension XCUIElement {
    /// L'élément existe, au plus tard au plafond commun. Les seules attentes d'existence
    /// des tests sont ces trois-là : `scripts/verifier-depot.sh` refuse tout délai écrit
    /// sur place — 8 s n'ont pas suffi à la feuille des notifications sur un runner
    /// chargé, et `main` en est sorti rouge sans que l'app ait tort (#147).
    func apparait() -> Bool { waitForExistence(timeout: Attente.plafond) }

    /// L'élément n'existe plus, au plus tard au plafond commun.
    func disparait() -> Bool { waitForNonExistence(timeout: Attente.plafond) }

    /// L'élément est-il là dans le délai d'une sonde (`Attente.sonde`) ? Le résultat se
    /// LIT (boucle, chemin facultatif, absence) ; il ne s'affirme pas par `XCTAssertTrue`.
    func sonde() -> Bool { waitForExistence(timeout: Attente.sonde) }

    /// L'élément est-il ENCORE là après `duree` secondes ? La seule attente qui dure exprès :
    /// elle prouve qu'un état passager est tenu (l'avis sous `-avis-durable`, #123).
    func demeure(_ duree: TimeInterval) -> Bool { !waitForNonExistence(timeout: duree) }

    /// L'élément est dans l'état `condition` — un format de `NSPredicate`, par exemple
    /// « hasKeyboardFocus == true » — au plus tard au plafond commun (ou après `duree`, l'un des
    /// délais d'`Attente`). La seule attente par prédicat des tests : `scripts/verifier-depot.sh`
    /// refuse les autres, dont chacune portait son propre délai.
    @MainActor
    func attendre(_ condition: String, pendant duree: TimeInterval = Attente.plafond) -> Bool {
        let etat = XCTNSPredicateExpectation(predicate: NSPredicate(format: condition), object: self)
        return XCTWaiter().wait(for: [etat], timeout: duree) == .completed
    }
}
