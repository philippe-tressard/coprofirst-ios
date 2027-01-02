// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

extension XCUIApplication {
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
        ouvrirLaRubrique(de: onglet, file: file, line: line)
        XCTAssertTrue(onglet.apparait(), "à toucher : l'onglet \(onglet) absent", file: file, line: line)
        // De côté, `toucher` fait glisser la rangée ; au-dessus (la page a défilé), on la remonte. Le cadre se lit
        // D'ABORD : hors de l'écran de côté, `isHittable` fait échouer le test au lieu de répondre (#888).
        Attente.repeter(auPlus: 6, tantQue: !deCote(onglet) && !onglet.isHittable) { swipeDown() }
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

    /// La RUBRIQUE d'un onglet d'une page à onglets, ouverte d'abord (#905) : rangé dans une rubrique fermée, l'onglet
    /// n'est pas à l'écran. Elle se reconnaît à son identifiant, qui porte ceux de ses onglets
    /// (`rubrique.fiches.baux.plan-lots`) : aucune table du site n'est recopiée ici. Rien à faire pour une page sans
    /// rubrique, une rubrique déjà ouverte, ou un onglet cherché autrement que par `elementAcces`.
    @MainActor
    private func ouvrirLaRubrique(de onglet: XCUIElement, file: StaticString, line: UInt) {
        guard let identifiant = onglet.identifiantCherche, identifiant.hasPrefix("onglet.") else { return }
        let motif = Self.motifDeRubrique(String(identifiant.dropFirst("onglet.".count)))
        // L'un des deux arrive avec la page : l'onglet, ou la rubrique qui le range.
        let lUnDesDeux = descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == %@ OR identifier MATCHES %@", identifiant, motif)).firstMatch
        guard lUnDesDeux.apparait(), !onglet.exists else { return }
        toucher(rubrique(de: String(identifiant.dropFirst("onglet.".count))), jusqua: onglet, file: file, line: line)
    }

    /// La rubrique qui range l'onglet `id` (`fiches`, sans « onglet. »), ouverte ou non : à attendre, ou dont
    /// l'absence dit que la barre n'offre pas cet onglet — fermée, sa rubrique le cache sans le retirer.
    func rubrique(de id: String) -> XCUIElement {
        descendants(matching: .any)
            .matching(NSPredicate(format: "identifier MATCHES %@", Self.motifDeRubrique(id))).firstMatch
    }

    private static func motifDeRubrique(_ id: String) -> String {
        "rubrique\\.(.+\\.)?" + NSRegularExpression.escapedPattern(for: id) + "(\\..+)?"
    }
}

/// L'identifiant par lequel `elementAcces` cherche un élément : absent de l'écran, l'élément ne sait pas le dire
/// (`identifier` échoue), et c'est lui qui nomme la rubrique à ouvrir (`ouvrirLaRubrique`, #905).
extension XCUIElement {
    /// La clé de l'objet associé : son adresse seule sert, jamais sa valeur.
    private nonisolated(unsafe) static var cle: UInt8 = 0

    var identifiantCherche: String? {
        get { objc_getAssociatedObject(self, &Self.cle) as? String }
        set { objc_setAssociatedObject(self, &Self.cle, newValue, .OBJC_ASSOCIATION_COPY_NONATOMIC) }
    }
}
