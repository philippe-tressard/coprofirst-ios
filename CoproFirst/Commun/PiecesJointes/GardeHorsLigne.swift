// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Ce qu'une page laisse garder hors ligne des fichiers qu'on y ouvre (#952) : rien de ce que
/// le conseil ou l'administration sont seuls à voir, leurs écrans ne se consultant pas sans
/// réseau. C'est la PAGE d'où l'on ouvre qui décide, pas le fichier : la même photo reste
/// gardée, ouverte depuis un dossier.
enum GardeHorsLigne {
    /// Les publics dont les pages gardent leurs fichiers — la liste blanche : une page neuve
    /// d'un autre public ne garde rien.
    static let publics: Set<String> = ["tous", "resident"]

    static func garde(_ page: PageDeNavigation) -> Bool { publics.contains(page.acces) }
}

extension EnvironmentValues {
    /// Les fichiers ouverts ici se gardent pour la consultation hors ligne. Posé par le
    /// registre des menus pour chaque page ; une vue poussée ou montrée dans la colonne de
    /// fiche n'en hérite pas, celui qui l'ouvre le lui rend (`ListeEtFiche`, `LienDansLaFiche`).
    @Entry var gardeHorsLigne = true
}
