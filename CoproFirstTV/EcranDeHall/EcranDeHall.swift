// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

/// Les textes de l'Apple TV, écrits une fois : les vues et les tests les lisent ici — la TV du
/// compte (#443), la seule que l'app serve depuis la coupure des écrans de hall (#464).
enum EcranDeHall {
    static let titre = "CoproFirst"
    static let sousTitre = "Apple TV"
    /// Avant l'entrée (#218, lot 2 ; #443) : ce que la TV montrera, et ce qu'elle attend.
    static let invitation = """
        Cette TV affichera vos alertes, le Fil et la Communauté de votre résidence. \
        Saisissez l'adresse de son site, ou essayez la démo.
        """
    /// Le libellé du champ, celui de l'iPhone (`ChampResidence`).
    static let libelleAdresse = "Votre résidence"
    static let exempleAdresse = "residence.example.com"
    static let continuer = "Continuer"
    static let changer = "Changer de résidence"

    // L'appairage (lot 3 ; #443) : le code, et où le saisir — depuis le profil, dans l'app de
    // l'iPhone ou sur le site (la TV du compte, au plancher depuis v3.133.14, #473).
    static let appairage = """
        Pour afficher vos alertes, le Fil et la Communauté, saisissez ce code depuis l'app \
        CoproFirst sur votre iPhone : Profil, puis « Mes TV ». Ou sur le site, dans votre profil.
        """
    static let demande = "Demande d'un code…"
    static func valable(jusqua heure: String) -> String { "Code valable jusqu'à \(heure)." }
    static let expire = "Ce code a expiré."
    static let nouveauCode = "Afficher un nouveau code"

    // Le Fil en tuiles (#429, maquette 5.2), lu avec le jeton du compte (#443).
    static let alertes = "Alertes"
    static let urgent = "Urgent"
    static let epingle = "Épinglé"
    static let etAussi = "Et aussi"
    static let filVide = "Rien à afficher pour l'instant"
    static let filVideMessage = "Vos alertes, le Fil et la Communauté s'afficheront ici."
    static let lectureDuFil = "Lecture du Fil…"
    static let voterDansLApp = "Votez dans l'app"
    static let soutenirDansLApp = "Soutenez dans l'app"
    static let repondreDansLApp = "Répondez dans l'app"
    static let ouvrirDansLApp = "Scannez pour ouvrir dans l'app"
    static let aDebattre = "à débattre"
    static func autresEpingles(_ nombre: Int) -> String {
        nombre > 1 ? "+\(nombre) autres épinglés" : "+1 autre épinglé"
    }
    static func autresAlertes(_ nombre: Int) -> String {
        nombre > 1 ? "+\(nombre) autres alertes" : "+1 autre alerte"
    }
    static func nonLues(_ nombre: Int) -> String { nombre > 1 ? "\(nombre) non lues" : "1 non lue" }
    static let lireDansLApp = "Lisez-les dans l'app"
    static func parAuteur(_ auteur: String) -> String { "Par \(auteur)" }
    static func votants(_ nombre: Int) -> String {
        "\(FormatsDuSite.nombre(nombre)) \(nombre > 1 ? "votes" : "vote")"
    }
    static func soutiens(_ nombre: Int) -> String {
        "\(FormatsDuSite.nombre(nombre)) \(nombre > 1 ? "soutiens" : "soutien")"
    }
    static func codeQR(_ titre: String) -> String { "Code QR : ouvrir « \(titre) » dans l'app" }

    // « Désappairer » (lot 5) : un geste local ; couper l'accès se fait là où il a été donné,
    // le profil du compte (#443). Le même dialogue offre « À propos » (#320) : aucun bouton à
    // l'écran pendant la diffusion.
    static let desappairer = "Désappairer"
    static let gestesTitre = "Cette TV"
    static let desappairerMessage = """
        « Désappairer » : la TV oublie son accès et affiche un nouveau code. Pour couper \
        l'accès lui-même, retirez la TV dans votre profil, rubrique « Mes TV », dans l'app \
        CoproFirst ou sur le site.
        """

    // « À propos » (#320) : le code de l'app et sa licence, puis les composants tiers.
    static let aPropos = "À propos"
    static let composantsTiers = "Composants tiers"
    static func versionApp(_ version: String?) -> String {
        version.map { "\(sousTitre)\(Separateur.point)version \($0)" } ?? sousTitre
    }
}
