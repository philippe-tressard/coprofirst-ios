// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import CoreGraphics

/// Les mesures propres à l'écran de hall (#218) — celles de la charte se lisent dans `Mise`.
/// L'Apple TV pose ses vues sur 1920 × 1080 points, lues à trois mètres et plus.
enum MiseTV {
    /// La largeur d'une phrase : au-delà, l'œil perd la ligne d'un bord à l'autre de l'écran
    /// (relevé au simulateur le 15/11/2026, la phrase d'attente courait sur 1 800 points).
    static let mesure: CGFloat = 1_200
    /// Le code d'appairage, lu de l'autre bout du hall : huit lettres, en chasse fixe.
    static let code: CGFloat = 140
    /// L'espace entre deux lettres du code : « B C D F », pas un mot.
    static let approcheCode: CGFloat = 16
    /// La place du code, réservée : l'en-tête ne saute pas quand le code arrive.
    static let placeCode: CGFloat = 260
    /// Entre deux blocs d'un même état (le code et son échéance).
    static let ecart: CGFloat = 24

    // Le Fil en tuiles (#429, maquette 5.2), sur 1920 × 1080 dans les marges sûres de tvOS :
    // 60 points en haut et en bas, 80 sur les côtés.
    static let largeurUtile: CGFloat = 1_920 - 2 * 80
    /// Entre deux tuiles, et entre deux rangées.
    static let joint: CGFloat = 24
    /// Le dedans d'une tuile, et son arrondi — celui des cartes de l'iPhone, à l'échelle du salon.
    static let dedans: CGFloat = 24
    static let rayon: CGFloat = 24
    /// Les cartes du carrousel visibles à la fois : quatre, lisibles à trois mètres.
    static let placesCarrousel = 4
    /// La hauteur d'une carte du carrousel : sa rubrique et sa date, son titre et deux lignes de
    /// texte (#582).
    static let carrousel: CGFloat = 250
    /// Le QR code d'une tuile, puis celui de la lecture : plus gros, lu de plus loin.
    static let codeQR: CGFloat = 80
    static let codeQRAgrandi: CGFloat = 260
    /// La lecture d'une tuile (#582) : la colonne du QR code à droite du texte.
    static let colonneLecture: CGFloat = 340
    /// La hauteur de ses photos, en rangée sous le texte (#928) : l'extrait d'un dossier et la rangée
    /// tiennent ensemble à l'écran, deux photos en paysage (4:3) ou trois en portrait côte à côte.
    static let photoEnRangee: CGFloat = 460
    /// L'en-tête de l'Accueil (#582) se pose À LA HAUTEUR de la barre des menus de tvOS, de part et
    /// d'autre : la grille garde la hauteur qu'elle avait sans barre. Le haut de l'en-tête, depuis
    /// le bord de l'écran (la barre se centre vers 80 points), et la place laissée au nom.
    static let hautDeLEnTete: CGFloat = 50
    static let largeurDuNom: CGFloat = 620
    /// Les menus de la barre (#582) : la colonne des alertes, à gauche de celle qui a le focus ; la
    /// hauteur d'une tuile de la Communauté, son titre, deux lignes et son compteur.
    static let listeDesAlertes: CGFloat = 640
    static let tuileDeCommunaute: CGFloat = 300
    /// Le focus d'une tuile : son agrandissement, celui des cartes de tvOS.
    static let focus: CGFloat = 1.04
}

/// Le rythme de la TV (#218, lot 3, 18/11/2026 ; #429) : ce que le serveur n'impose pas.
enum RythmeTV {
    /// Le fondu d'un état du Fil au suivant, sous le mouvement réduit — un changement ambiant,
    /// pas une réponse au geste.
    static let fondu: Double = 0.6

    // Le Fil en tuiles (#429) : fixe dans l'app au départ ; un réglage par écran dans l'Espace
    // CS pourra venir (« à arbitrer » de #429).
    /// Le carrousel avance d'une carte, par cran (12 à 15 s), jamais en continu.
    static let cran: Duration = .seconds(13)
    /// La lecture d'une tuile (#582) : le temps de lire le titre avant que le texte défile, sa
    /// vitesse (en points par seconde, une ligne de `.body` toutes les 1,5 s environ), et, sous
    /// le mouvement réduit, une page entière à la fois, toutes les `pageReduite`.
    static let avantDefilement: Duration = .seconds(4)
    static let vitesseDefilement: Double = 30
    /// Celle de la rangée de photos (#928) : une image se regarde plus vite qu'une ligne ne se lit.
    static let vitessePhotos: Double = 60
    static let pageReduite: Duration = .seconds(10)
    /// Sans un geste de la télécommande, l'écran revient à l'Accueil, et le carrousel repart.
    static let inactivite: Duration = .seconds(120)
    /// Entre deux lectures du Fil : un vote compte à l'écran dans la minute.
    static let relectureDuFil: Duration = .seconds(60)
}
