// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Une installation de CoproFirst : une résidence, à son adresse. Aucun annuaire ne
/// les liste — l'app ne connaît que celles que l'utilisateur a saisies ou scannées.
struct Installation: Codable, Hashable, Sendable, Identifiable {
    /// L'adresse du site, réduite à `https://<hôte>`.
    var adresse: URL
    /// Le nom de la résidence (`site_nom` de GET /config).
    var nom: String
    /// Un logo téléversé par la résidence (`site_logo` non vide).
    var aUnLogo: Bool
    /// Le code de sa palette (`site_palette`), absent avant les versions qui le servent.
    var codePalette: String?
    /// L'ordre de navigation réglé par l'administration (`pages_order`).
    var ordrePages: [String]?
    /// Ce que l'administration a écrit pour chaque page (`page_config_<id>`).
    /// Facultatif : une résidence retenue par une version antérieure se relit encore.
    var surchargesPages: [String: SurchargePage]?
    /// Qui est l'utilisateur ici, au dernier passage (GET /auth/me) — facultatif.
    var profil: ProfilResidence?
    /// Le contrat d'API qu'elle sert (`version_contrat`), tel que servi — absent d'une
    /// résidence retenue avant #70 : il se relit à la découverte suivante.
    var versionContrat: String?
    /// Une variante du logo pour le fond sombre (`site_logo_sombre` non vide, #70).
    var aUnLogoSombre: Bool?
    /// L'opérateur de la plateforme est désigné par l'exploitant — une instance commune
    /// (`operateur_par_exploitant` = `1`, clé CALCULÉE par le serveur, `utils/config_publique`) :
    /// la fiche d'un compte opérateur le dit à la place du geste (#94). Absent d'une
    /// résidence retenue avant #94, ou d'une installation qui ne le sert pas : rien n'est dit.
    var operateurParExploitant: Bool?
    /// Suspendue par la référence CoproFirst : en lecture seule, toute écriture est refusée
    /// (`installation_suspendue` = `1`, clé CALCULÉE par le serveur, Registre R6 #262). Absent
    /// d'une installation qui ne le sert pas, ou d'une résidence retenue avant : non suspendue.
    var suspendue: Bool?
    /// L'adresse que la résidence DÉCLARE (`site_url`, dérivée par le serveur) : celle de ses
    /// passkeys, et l'émetteur du code de connexion (#804) — autre que `adresse` quand la
    /// résidence s'ouvre par un second nom. Absente d'une résidence retenue avant #804.
    var adresseDeclaree: String?
    /// La démonstration (`mode_demo` = `1`) : le serveur y ferme la connexion par passkey (#804).
    var demonstration: Bool?
    /// La version la plus ancienne de l'app qu'elle demande (`version_minimale_coprofirst-ios`, `vX.Y.Z` ou vide,
    /// coprofirst#4301) : en dessous, une invitation à mettre à jour (`MiseAJour`, #890).
    var versionMinimale: String?

    init(
        adresse: URL, nom: String, aUnLogo: Bool, codePalette: String? = nil,
        ordrePages: [String]? = nil, surchargesPages: [String: SurchargePage]? = nil,
        versionContrat: String? = nil, aUnLogoSombre: Bool? = nil, operateurParExploitant: Bool? = nil,
        suspendue: Bool? = nil, adresseDeclaree: String? = nil, demonstration: Bool? = nil,
        versionMinimale: String? = nil
    ) {
        self.versionMinimale = versionMinimale
        self.adresse = adresse
        self.nom = nom
        self.aUnLogo = aUnLogo
        self.codePalette = codePalette
        self.ordrePages = ordrePages
        self.surchargesPages = surchargesPages
        self.versionContrat = versionContrat
        self.aUnLogoSombre = aUnLogoSombre
        self.operateurParExploitant = operateurParExploitant
        self.suspendue = suspendue
        self.adresseDeclaree = adresseDeclaree
        self.demonstration = demonstration
    }

    /// Ce que GET /config redit à chaque relecture, sans repasser par la découverte : la
    /// suspension (#262), le contrat (#512), l'adresse déclarée et la démonstration (#804).
    mutating func reprendreServi(_ servie: Installation) {
        suspendue = servie.suspendue
        versionContrat = servie.versionContrat
        adresseDeclaree = servie.adresseDeclaree
        demonstration = servie.demonstration
    }

    var id: URL { adresse }
    var palette: Palette { .pour(code: codePalette) }
    /// La barre du bas de cette résidence, dans son ordre.
    var pages: [PageDeNavigation] {
        OrdrePages.ordonner(PagesParDefaut.toutes, ordre: ordrePages, surcharges: surchargesPages ?? [:])
    }
    var hote: String { adresse.host() ?? adresse.absoluteString }
    /// Le contrat servi, lu par ses nombres — `nil` s'il est absent ou illisible.
    var contrat: VersionContrat? { VersionContrat(versionContrat) }

    /// Sert-elle ce qu'ouvre la PORTE `porte` (`.plancher`, une porte générée…) ? Un contrat
    /// absent ou illisible n'ouvre aucune porte : l'app garde les gestes du plancher.
    func sert(_ porte: VersionContrat) -> Bool { contrat.map { $0 >= porte } ?? false }

    /// À la découverte : une installation qui SERT un contrat plus ancien que le plancher
    /// ne s'ouvre pas — ses réponses ne se décoderaient pas, et l'utilisateur lirait
    /// « La résidence n'a pas pu répondre » à chaque écran (#83). Une version absente ou
    /// illisible ne bloque pas : l'app ne devine pas une version (`VersionContrat`).
    func exigerLePlancher() throws {
        if let contrat, contrat < .plancher { throw ErreurService.residenceAMettreAJour }
    }

    /// L'adresse du logo téléversé par la résidence pour ce fond — `nil` sans logo
    /// (l'app montre alors celui de CoproFirst, comme le site son logo neutre).
    ///
    /// Sur un fond sombre, la variante `sombre` n'est demandée qu'à une installation
    /// qui en a téléversé une (`site_logo_sombre`), comme `LogoResidence.svelte` : sinon
    /// le logo lui-même, à la même adresse qu'au clair — aucune requête de plus. Le
    /// plancher sert la variante (contrat 1.15.0) : aucune porte de version (#254).
    ///
    /// La demande est la CLÉ du cache (`ImagesGardees.logos`) et ce que lit
    /// `ServiceCoproFirst.logo`, par le client généré (#345) : la règle s'écrit ici seulement.
    func logo(sombre: Bool) -> LogoDemande? {
        guard aUnLogo else { return nil }
        return LogoDemande(installation: adresse, sombre: sombre && aUnLogoSombre == true)
    }
}

/// Le logo d'une installation, au clair ou dans sa variante du fond sombre (#70).
struct LogoDemande: Hashable, Sendable {
    let installation: URL
    let sombre: Bool
}

extension Installation {
    /// L'installation que décrit GET /config — `nil` si rien n'y nomme une résidence.
    init?(adresse: URL, config cles: [String: String]) {
        guard let nom = cles["site_nom"], !nom.isEmpty else { return nil }
        let prefixe = "page_config_"
        let surcharges = cles.reduce(into: [String: SurchargePage]()) { surcharges, cle in
            guard cle.key.hasPrefix(prefixe), let surcharge = SurchargePage(json: cle.value) else { return }
            surcharges[String(cle.key.dropFirst(prefixe.count))] = surcharge
        }
        self.init(
            adresse: adresse, nom: nom, aUnLogo: !(cles["site_logo"] ?? "").isEmpty,
            codePalette: cles["site_palette"], ordrePages: OrdrePages.lire(cles["pages_order"]),
            surchargesPages: surcharges, versionContrat: cles["version_contrat"],
            aUnLogoSombre: !(cles["site_logo_sombre"] ?? "").isEmpty,
            operateurParExploitant: cles["operateur_par_exploitant"] == "1",
            suspendue: cles["installation_suspendue"]?.trimmingCharacters(in: .whitespaces) == "1",
            adresseDeclaree: cles["site_url"], demonstration: cles["mode_demo"] == "1",
            versionMinimale: cles["version_minimale_coprofirst-ios"])
    }
}

/// L'adresse saisie ou scannée, ramenée à `https://<hôte>` — ou rien.
enum AdresseInstallation {
    static func normaliser(_ saisie: String) -> URL? {
        var texte = saisie.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !texte.isEmpty, !texte.contains(" ") else { return nil }
        if texte.hasPrefix("http://") {
            // Jamais en clair : l'app parle HTTPS, comme les installations.
            texte = String(texte.dropFirst("http://".count))
        }
        if !texte.hasPrefix("https://") {
            texte = "https://" + texte
        }
        guard let composants = URLComponents(string: texte),
            let hote = composants.host, hote.contains("."), !hote.hasPrefix("."), !hote.hasSuffix(".")
        else { return nil }
        var propre = URLComponents()
        propre.scheme = "https"
        propre.host = hote
        propre.port = composants.port
        return propre.url
    }

    /// L'adresse telle qu'on la saisirait : l'hôte, et son port s'il en a un.
    static func enSaisie(_ adresse: URL) -> String {
        (adresse.host() ?? "") + (adresse.port.map { ":\($0)" } ?? "")
    }
}
