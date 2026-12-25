// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

/// Les mots du plan des lots (#747) : ceux du site (`PlanNiveau`, `NiveauSitue`, `PlansDesLots`).
enum TextesPlan {
    static var ouSeTrouve: String { Langue.texte("Où se trouve mon lot") }
    static var source: String {
        Langue.texte(
            """
            Plan indicatif, dessiné d’après les contours du cadastre et de la BD TOPO de l’IGN. Il situe les lots ; \
            il ne vaut ni mesurage, ni titre.
            """)
    }
    static var agrandir: String { Langue.texte("Agrandir") }
    static var reduire: String { Langue.texte("Réduire") }
    static var toutVoir: String { Langue.texte("Tout voir") }
    static func plan(_ batiment: String, _ niveau: String) -> String {
        Langue.texte("Plan : \(batiment), \(niveau)")
    }
    static func echec(_ phrase: String) -> String {
        Langue.texte("Le plan de votre étage n’a pas pu être chargé : \(phrase)")
    }
    static func partage(_ lots: String) -> String {
        Langue.texte("\(lots) : la pièce dessinée réunit plusieurs lots, son emplacement exact n’y figure pas.")
    }
    static func pasDessines(_ nombre: Int) -> String {
        if nombre > 1 { return Langue.texte("Pas encore dessinés sur le plan :") }
        return Langue.texte("Pas encore dessiné sur le plan :")
    }
}
