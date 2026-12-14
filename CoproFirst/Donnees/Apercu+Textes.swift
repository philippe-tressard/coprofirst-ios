// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

/// Les textes des trois premières cartes du fil inventé (`Apercu.premieres`), dans une langue
/// (#592). Un contenu INVENTÉ, comme celui d'une copropriété : il ne passe pas par le catalogue
/// de l'interface. Ce qu'un serveur servirait (le délai, la pastille « qui la lit ») est à la
/// forme de coprofirst v3.150.3 (`messages_api.json` : « J-{jours} » / « D-{jours} », « Jour J » /
/// « Today », `lectures`), comme l'aperçu de l'app Android (coprofirst-android#518).
struct TextesApercu {
    let fuite, fuiteDetail, parking: String
    let coupure, coupureDetail, dans2Jours: String
    let ramonage, ramonageDetail, jourJ, batimentB: String
    /// Le nom de la pastille « qui la lit » dans `Apercu.lecturesServies`.
    let lectureCopros: String

    static func de(_ langue: Langue) -> TextesApercu {
        switch langue {
        case .fr: francais
        case .en: anglais
        }
    }

    static let francais = TextesApercu(
        fuite: "Fuite d'eau au plafond du parking",
        fuiteDetail: "<p>Niveau -1, place 12. Le plombier passe dans la <em>matinée</em>.</p>",
        parking: "Parking",
        coupure: "Coupure d'eau jeudi de 9 h à 12 h",
        coupureDetail: "Remplacement d'une vanne dans la cave du bâtiment A.",
        dans2Jours: "J-2",
        ramonage: "Ramonage des conduits de cheminée",
        ramonageDetail: "Le ramoneur passe dans les caves du bâtiment B.",
        jourJ: "Jour J",
        batimentB: "Bâtiment B",
        lectureCopros: "copros")

    static let anglais = TextesApercu(
        fuite: "Water leak from the car park ceiling",
        fuiteDetail: "<p>Level -1, space 12. The plumber is coming in the <em>morning</em>.</p>",
        parking: "Car park",
        coupure: "Water cut-off on Thursday from 9 am to 12 noon",
        coupureDetail: "A valve is being replaced in the cellar of building A.",
        dans2Jours: "D-2",
        ramonage: "Chimney flue sweeping",
        ramonageDetail: "The chimney sweep is coming to the cellars of building B.",
        jourJ: "Today",
        batimentB: "Building B",
        lectureCopros: "copros.en")
}
