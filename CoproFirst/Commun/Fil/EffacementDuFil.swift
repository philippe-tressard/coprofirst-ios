// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// La carte d'un Bug s'EFFACE au Fil (#733, coprofirst#3848) : le serveur la dit discrète
/// (`meta.affaire.discret`, `nature_affaire.discret_au_fil`) et la carte prend l'allure d'une
/// carte archivée (`allureArchive`), son classement « Bug » en teinte secondaire. La liste
/// Dossiers n'est pas concernée (divergence déclarée côté site). Un Bug URGENT s'efface aussi, à la
/// règle servie (arbitrage n° 97 du site) : la carte garde son liseré et « Urgent », en rouge.
extension ElementDuFil {
    /// Le tracé Lucide de la gouttière d'un Bug (`classeDuFlux` du site), embarqué.
    static let pictogrammeBug = "bug"

    /// La carte s'efface : le serveur la dit discrète, et lui seul — l'app n'y ajoute rien.
    var effacee: Bool { affaireDiscrete }

    /// Le classement d'une carte effacée : « Bug », à la place de la nature de l'affaire (la
    /// gouttière « BUG » du site, au lieu de « DOSS. »). La rubrique de l'événement (« Dossier
    /// résolu », « Dossier mis à jour ») reste dite. « Bug » s'écrit pareil en anglais
    /// (abrégé identique, coprofirst#3848).
    var classementBug: String? { effacee ? Langue.texte("Bug") : nil }
}

extension View {
    /// L'allure d'une carte ARCHIVÉE (« allure d'archive » du site) : les couleurs s'atténuent, le
    /// contraste du texte reste. La même pour une affaire archivée et un Bug effacé au Fil.
    func allureArchive(_ archive: Bool = true) -> some View {
        saturation(archive ? 0.25 : 1)
    }
}
