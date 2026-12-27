// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Par où une passkey se présente à une installation (#725, #804) — ce que l'écran de
/// connexion offre, ou ce qu'il dit à la place.
enum VoiePasskey: Equatable, Sendable {
    /// La feuille d'iOS, dans l'app : un domaine que ses droits déclarent.
    case native
    /// La page de connexion du site, dans le navigateur du système : toute autre installation.
    case navigateur
    /// La résidence s'ouvre ici par un second nom : ses passkeys valent à l'adresse déclarée.
    case adresseDeclaree(URL)
    /// iOS ne sait pas rendre la main à l'app par une adresse `https`.
    case iosAMettreAJour
    /// Elle sert les passkeys, pas encore leur connexion par le navigateur (porte `.connexionApp`).
    case residenceAMettreAJour
    /// Rien à offrir ni à dire.
    case aucune

    /// Le bouton « Se connecter avec une passkey » s'offre-t-il ?
    var offerte: Bool { self == .native || self == .navigateur }

    /// Ce que l'écran dit quand le bouton ne s'offre pas, ou `nil`.
    var phrase: String? {
        switch self {
        case .native, .navigateur, .aucune: nil
        case .adresseDeclaree(let adresse): TextesPasskey.autreNom(AdresseInstallation.enSaisie(adresse))
        case .iosAMettreAJour: TextesPasskey.iosAMettreAJour
        case .residenceAMettreAJour: TextesPasskey.residenceAMettreAJour
        }
    }
}

/// Où l'app peut présenter une passkey, et comment — la seule règle, que le service réel et
/// l'API simulée lisent ici.
enum PasskeysDeLApp {
    /// Les domaines `webcredentials:` des droits (`project.yml`) où une passkey se présente DANS
    /// l'app, que `PasskeyTests` confronte au fichier. Un domaine s'inscrit AU BUILD : à un autre,
    /// la passkey passe par le navigateur (#804). La démo n'y est pas : le serveur y suspend les
    /// passkeys (`passkey_admin.passkeys_offertes`).
    static let domaines: Set<String> = ["5hostachy.fr"]

    /// iOS 17.4 rend la main à l'app par une adresse `https` ; avant, l'app reste ouverte sans ce
    /// geste, et le dit (décidé le 25/12/2026, spec §9 de coprofirst#3905).
    static let iosDuRetour = OperatingSystemVersion(majorVersion: 17, minorVersion: 4, patchVersion: 0)
    /// La plus ancienne version où le parcours est PROUVÉ (26.5 et 27.2, #804). Entre les deux, il
    /// est INCONNU : il ne s'offre pas (arbitrage du 25/12/2026, coprofirst#3905). Un essai qui le
    /// prouve plus tôt baisse ce nombre.
    static let iosProuve = OperatingSystemVersion(majorVersion: 26, minorVersion: 0, patchVersion: 0)

    static func voie(
        _ installation: Installation, domaines: Set<String> = domaines,
        ios: OperatingSystemVersion = ProcessInfo.processInfo.operatingSystemVersion
    ) -> VoiePasskey {
        // Contrat absent ou illisible : INCONNU, rien ne s'offre ni ne se dit.
        guard installation.sert(.plancher) else { return .aucune }
        if domaines.contains(installation.hote.lowercased()) { return .native }
        // `nil` : retenue avant #804 et pas encore relue. INCONNU, rien ne se dit d'elle.
        guard installation.demonstration == false else { return .aucune }
        guard installation.sert(.connexionApp) else { return .residenceAMettreAJour }
        guard ios.atteint(iosDuRetour) else { return .iosAMettreAJour }
        guard ios.atteint(iosProuve) else { return .aucune }
        // Une adresse déclarée absente, ou en clair (secours, réseau local) : la page dit son refus.
        guard let servie = installation.adresseDeclaree, servie.lowercased().hasPrefix("https://"),
            let declaree = AdresseInstallation.normaliser(servie), declaree != installation.adresse
        else { return .navigateur }
        return .adresseDeclaree(declaree)
    }
}

extension OperatingSystemVersion {
    func atteint(_ seuil: OperatingSystemVersion) -> Bool {
        [majorVersion, minorVersion, patchVersion].lexicographicallyPrecedes(
            [seuil.majorVersion, seuil.minorVersion, seuil.patchVersion]) == false
    }
}

extension ServiceCoproFirst {
    /// La connexion par passkey s'offre-t-elle à cette installation (#725) ?
    func passkeysOffertes(_ installation: Installation) -> Bool { voieDeLaPasskey(installation).offerte }
}
