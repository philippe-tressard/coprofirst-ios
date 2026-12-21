// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// La carte d'un Bug s'EFFACE au Fil (#733, coprofirst#3848) : le serveur la dit discrète
/// (`meta.affaire.discret`, `nature_affaire.discret_au_fil`) et la carte prend l'allure d'une
/// carte archivée (`allureArchive`), son classement « Bug » en teinte secondaire. La liste
/// Dossiers n'est pas concernée (divergence déclarée côté site). Une urgence ne s'efface jamais.
extension ElementDuFil {
    /// Le tracé Lucide de la gouttière d'un Bug (`classeDuFlux` du site), embarqué.
    static let pictogrammeBug = "bug"

    /// La carte s'efface : servie discrète, et ni au registre urgent ni au liseré rouge — « Urgent »
    /// est une case, pas une catégorie, et ne se tait pas parce que le dossier est un Bug.
    var effacee: Bool { affaireDiscrete && !urgent && !lisereRouge }

    /// Le mot du classement qui ouvre la carte : « Urgent », « Bug » d'une carte effacée, sinon la
    /// rubrique. « Bug » s'écrit pareil en anglais (abrégé identique, coprofirst#3848).
    var libelleDeRubrique: String {
        if urgent { return Langue.texte("Urgent") }
        return effacee ? Langue.texte("Bug") : nature.libelle
    }
}

extension View {
    /// L'allure d'une carte ARCHIVÉE (« allure d'archive » du site) : les couleurs s'atténuent, le
    /// contraste du texte reste. La même pour une affaire archivée et un Bug effacé au Fil.
    func allureArchive(_ archive: Bool = true) -> some View {
        saturation(archive ? 0.25 : 1)
    }
}
