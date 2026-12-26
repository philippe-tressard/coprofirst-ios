// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

/// Les mots de l'onglet, ceux du site (`plan-lots/`).
enum TextesPlanLots {
    static var indication: String { Langue.texte("214, parking 12…") }
    static var vue: String { Langue.texte("Vue") }
    static var plan: String { Langue.texte("Plan") }
    static var coupe: String { Langue.texte("Coupe") }
    static var batiment: String { Langue.texte("Bâtiment") }
    static var etage: String { Langue.texte("Étage") }
    static var residence: String { Langue.texte("Résidence") }

    static func trouves(_ nombre: Int) -> String {
        let n = FormatsDuSite.nombre(nombre)
        return nombre > 1 ? Langue.texte("\(n) lots trouvés") : Langue.texte("\(n) lot trouvé")
    }
    static func horsPlan(_ nombre: Int) -> String {
        let n = FormatsDuSite.nombre(nombre)
        if nombre > 1 { return Langue.texte("dont \(n) pas encore dessinés : ils sont dans la coupe.") }
        return Langue.texte("dont \(n) pas encore dessiné : il est dans la coupe.")
    }

    static var impossible: String { Langue.texte("Impossible d’afficher le plan des lots") }
    static var aucunLot: String { Langue.texte("Aucun lot enregistré.") }

    // La coupe
    static var aideCoupe: String {
        Langue.texte(
            """
            Schéma, pas à l’échelle : les cases suivent les numéros, pas leur place sur le palier. Une case ouvre \
            la fiche du lot.
            """)
    }
    static var etageInconnu: String { Langue.texte("Étage non renseigné") }
    static var sansCirculation: String { Langue.texte("Sans circulation") }
    static var nonSitues: String { Langue.texte("Non situés") }
    static var aideNonSitues: String {
        Langue.texte("Bâtiment non renseigné : la fiche du lot dit ce qui manque.")
    }
    static func lot(_ numero: String) -> String { Langue.texte("lot \(numero)") }
    static func nomEtPorte(_ nom: String, _ porte: String) -> String { Langue.texte("\(nom), n° \(porte)") }

    // Le plan
    static var toucher: String { Langue.texte("Touchez un lot pour le nommer et ouvrir sa fiche.") }
    static func fiche(_ lot: String) -> String { Langue.texte("Fiche : \(lot)") }
    static var planResidence: String { Langue.texte("Plan de la résidence") }
    static var contourResidence: String {
        Langue.texte("Le contour des bâtiments de la résidence, à l’échelle.")
    }

    // Une résidence qui ne sert pas encore le plan à l'app
    static var plusTardTitre: String { Langue.texte("Le plan des lots n’est pas encore servi à l’application") }
    static var plusTard: String {
        Langue.texte("Il s’ouvrira ici à la prochaine mise à jour de la résidence.")
    }
}
