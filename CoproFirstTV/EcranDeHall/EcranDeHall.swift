// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Les textes de l'Apple TV, écrits une fois : les vues et les tests les lisent ici — la TV du
/// compte (#443), la seule que l'app serve depuis la coupure des écrans de hall (#464). Elle est
/// PERSONNELLE : ses textes suivent la langue de l'appareil (`Langue.texte`, #540).
enum EcranDeHall {
    static let titre = "CoproFirst"
    static let sousTitre = "Apple TV"  // langue : la marque, qui ne se traduit pas
    /// Avant l'entrée (#218, lot 2 ; #443) : ce que la TV montrera, et ce qu'elle attend.
    static var invitation: String {
        Langue.texte(
            """
            Cette TV affichera vos alertes, le Fil et la Communauté de votre résidence. \
            Saisissez l'adresse de son site, ou essayez la démo.
            """)
    }
    /// Le libellé du champ, celui de l'iPhone (`ChampResidence`).
    static var libelleAdresse: String { Langue.texte("Votre résidence") }
    static let exempleAdresse = "residence.example.com"
    static var continuer: String { Langue.texte("Continuer") }
    static var changer: String { Langue.texte("Changer de résidence") }

    // L'appairage (lot 3 ; #443) : le code, et où le saisir — depuis le profil, dans l'app de
    // l'iPhone ou sur le site (la TV du compte, au plancher depuis v3.133.14, #473).
    static var appairage: String {
        Langue.texte(
            """
            Pour afficher vos alertes, le Fil et la Communauté, saisissez ce code depuis l'app \
            CoproFirst sur votre iPhone : Profil, puis « Mes TV ». Ou sur le site, dans votre profil.
            """)
    }
    static var demande: String { Langue.texte("Demande d'un code…") }
    static func valable(jusqua heure: String) -> String { Langue.texte("Code valable jusqu'à \(heure).") }
    static var expire: String { Langue.texte("Ce code a expiré.") }
    static var nouveauCode: String { Langue.texte("Afficher un nouveau code") }

    // Le Fil en tuiles (#429, maquette 5.2), lu avec le jeton du compte (#443).
    static var alertes: String { Langue.texte("Alertes") }
    static var urgent: String { Langue.texte("Urgent") }
    static var epingle: String { Langue.texte("Épinglé") }
    static var etAussi: String { Langue.texte("Et aussi") }
    static var filVide: String { Langue.texte("Rien à afficher pour l'instant") }
    static var filVideMessage: String { Langue.texte("Vos alertes, le Fil et la Communauté s'afficheront ici.") }
    static var lectureDuFil: String { Langue.texte("Lecture du Fil…") }
    static var voterDansLApp: String { Langue.texte("Votez dans l'app") }
    static var soutenirDansLApp: String { Langue.texte("Soutenez dans l'app") }
    static var repondreDansLApp: String { Langue.texte("Répondez dans l'app") }
    static var ouvrirDansLApp: String { Langue.texte("Scannez pour ouvrir dans l'app") }
    static var aDebattre: String { Langue.texte("à débattre") }
    static func autresEpingles(_ nombre: Int) -> String {
        nombre > 1 ? Langue.texte("+\(String(nombre)) autres épinglés") : Langue.texte("+1 autre épinglé")
    }
    static func autresAlertes(_ nombre: Int) -> String {
        nombre > 1 ? Langue.texte("+\(String(nombre)) autres alertes") : Langue.texte("+1 autre alerte")
    }
    static var lireDansLApp: String { Langue.texte("Lisez-les dans l'app") }
    static func parAuteur(_ auteur: String) -> String { Langue.texte("Par \(auteur)") }
    // 0 a sa clé : l'anglais y met le pluriel (« 0 votes »), le français garde « 0 vote ».
    static func votants(_ nombre: Int) -> String {
        if nombre == 0 { return Langue.texte("0 vote") }
        let affiche = FormatsDuSite.nombre(nombre)
        return nombre > 1 ? Langue.texte("\(affiche) votes") : Langue.texte("\(affiche) vote")
    }
    static func soutiens(_ nombre: Int) -> String {
        if nombre == 0 { return Langue.texte("0 soutien") }
        let affiche = FormatsDuSite.nombre(nombre)
        return nombre > 1 ? Langue.texte("\(affiche) soutiens") : Langue.texte("\(affiche) soutien")
    }
    static func codeQR(_ titre: String) -> String { Langue.texte("Code QR : ouvrir « \(titre) » dans l'app") }
    static func photos(_ nombre: Int) -> String {
        nombre > 1 ? Langue.texte("\(String(nombre)) photos") : Langue.texte("1 photo")
    }
    static var photoIndisponible: String { Langue.texte("Photo indisponible") }
    /// Les photos entières à l'écran, pour VoiceOver : « Photos 2 à 3 sur 6 », « Photo 6 sur 6 ».
    static func photosVues(_ rangs: ClosedRange<Int>, sur total: Int) -> String {
        let (premiere, derniere) = (String(rangs.lowerBound + 1), String(rangs.upperBound + 1))
        return rangs.count > 1
            ? Langue.texte("Photos \(premiere) à \(derniere) sur \(String(total))")
            : Langue.texte("Photo \(premiere) sur \(String(total))")
    }
    /// La place de la première carte du carrousel dans le reste du Fil : « 5 sur 12 ».
    static func position(_ premiere: Int, sur total: Int) -> String {
        Langue.texte("\(String(premiere + 1)) sur \(String(total))")
    }

    // La télécommande (#582) : la barre des menus, et la lecture d'une tuile ouverte.
    static var accueil: String { Langue.texte("Accueil") }
    static var reglages: String { Langue.texte("Réglages") }
    static var lectureAutomatique: String { Langue.texte("Défilement automatique") }
    static var lectureEnPause: String { Langue.texte("En pause") }
    static var lectureFinie: String { Langue.texte("Tout est lu") }
    static var pourArreter: String { Langue.texte("Lecture/Pause pour l'arrêter") }
    static var pourReprendre: String { Langue.texte("Lecture/Pause pour reprendre") }
    static var pourRelire: String { Langue.texte("Lecture/Pause pour relire") }
    static var glisserPourDefiler: String { Langue.texte("Glissez vers le haut ou le bas pour faire défiler") }
    static var glisserPourLesPhotos: String { Langue.texte("Glissez vers la gauche ou la droite pour les photos") }

    // Les menus de la barre (#582) : Alertes, Fil, Communauté.
    static var fil: String { Langue.texte("Fil") }
    static var communaute: String { Langue.texte("Communauté") }
    static var tout: String { Langue.texte("Tout") }
    static var nonLue: String { Langue.texte("Non lue") }
    static var lireEnEntier: String { Langue.texte("Cliquez pour lire en entier") }
    static var aucuneAlerte: String { Langue.texte("Aucune alerte") }
    static var aucuneAlerteMessage: String { Langue.texte("Les alertes de votre cloche s'afficheront ici.") }
    static var filVideMenu: String { Langue.texte("Le Fil est vide") }
    static var communauteVide: String { Langue.texte("Rien dans la Communauté pour l'instant") }
    static var sondages: String { Langue.texte("Sondages") }
    static var idees: String { Langue.texte("Idées") }
    static var petitesAnnonces: String { Langue.texte("Petites annonces") }
    static func sondagesOuverts(_ nombre: Int) -> String {
        nombre > 1 ? Langue.texte("\(String(nombre)) ouverts") : Langue.texte("\(String(nombre)) ouvert")
    }
    static func enCours(_ nombre: Int) -> String { Langue.texte("\(String(nombre)) en cours") }
    /// Le compteur d'un sondage, puis sa clôture, avec le mot de l'iPhone (`ModeleSondage`) :
    /// « 29 votes · Clôture le 20/12/2026 ».
    static func compteur(_ sondage: SondageALaUne) -> String {
        [votants(sondage.votants), cloture(sondage)].compactMap { $0 }.joined(separator: Separateur.point)
    }

    /// « Clôture le 20/11/2026 », le mot de l'iPhone ; rien sans date servie.
    static func cloture(_ sondage: SondageALaUne) -> String? {
        sondage.clotureLe.map { Langue.texte("Clôture le \(FormatsDuSite.dateCourte($0))") }
    }

    // « Désappairer » (lot 5) : un geste local ; couper l'accès se fait là où il a été donné,
    // le profil du compte (#443). Il vit dans Réglages, avec « À propos » (#320, #582).
    static var desappairer: String { Langue.texte("Désappairer") }
    static var gestesTitre: String { Langue.texte("Cette TV") }
    static var desappairerMessage: String {
        Langue.texte(
            """
            « Désappairer » : la TV oublie son accès et affiche un nouveau code. Pour couper \
            l'accès lui-même, retirez la TV dans votre profil, rubrique « Mes TV », dans l'app \
            CoproFirst ou sur le site.
            """)
    }

    // « À propos » (#320) : le code de l'app et sa licence, puis les composants tiers.
    static var aPropos: String { Langue.texte("À propos") }
    static var composantsTiers: String { Langue.texte("Composants tiers") }
    static func versionApp(_ version: String?) -> String {
        version.map { "\(sousTitre)\(Separateur.point)version \($0)" } ?? sousTitre
    }
}
