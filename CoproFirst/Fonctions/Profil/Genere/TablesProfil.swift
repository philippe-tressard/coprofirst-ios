// GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.
// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
//
// swift-format-ignore-file
// Source : philippe-tressard/coprofirst v3.135.0 (commit b5acee75545bc897cfed675ffe2ed1a434282c14), front/src/lib/theme.ts#COOKIE_THEME, front/src/lib/theme.ts#THEME_PAR_DEFAUT, front/src/lib/theme.ts#OPTIONS_THEME, front/src/lib/preferences.ts#CANAUX_NOTIFS, front/src/lib/roles.ts#STATUTS_DEMANDABLES (tables-clients.json) ; api/app/utils/preferences_mail.py#DEFAUTS, api/app/utils/mots_de_passe.py#LONGUEUR_MIN_MOT_DE_PASSE, api/app/auth/mot_de_passe_a_changer.py#MOTIF (constantes-clients.json).

/// Ce que le site écrit du Profil et que le contrat ne sert pas.
enum TablesProfil {
    /// Le thème : une préférence de l'APPAREIL (le cookie du site), ses choix (`OPTIONS_THEME`).
    static let cleTheme = "theme"
    static let themeParDefaut = "auto"
    static var optionsTheme: [OptionTheme] {
        [
            OptionTheme(
                code: "auto",
                libelle: Langue.texte("Automatique"),
                detail: Langue.texte("Suit le réglage de l’appareil")),
            OptionTheme(code: "clair", libelle: Langue.texte("Clair"), detail: Langue.texte("Toujours clair")),
            OptionTheme(code: "sombre", libelle: Langue.texte("Sombre"), detail: Langue.texte("Toujours sombre")),
        ]
    }
    /// Les défauts d'une préférence jamais réglée — ceux du SERVEUR (`DEFAUTS`).
    static let defautsPreferences: [String: Bool] = [
        "mon_batiment_mail": true,
        "autres_batiments_mail": false,
        "mon_batiment_app": true,
        "autres_batiments_app": true,
    ]
    /// Les deux canaux et leurs deux cases (`CANAUX_NOTIFS`).
    static var canauxNotifications: [CanalNotifications] {
        [
            CanalNotifications(
                titre: Langue.texte("Notifications par e-mail"),
                mon: "mon_batiment_mail",
                autres: "autres_batiments_mail"),
            CanalNotifications(
                titre: Langue.texte("Notifications dans l'application"),
                mon: "mon_batiment_app",
                autres: "autres_batiments_app"),
        ]
    }
    /// Les profils qu'on peut demander depuis son profil (`STATUTS_DEMANDABLES`).
    static let statutsDemandables: [String] = [
        "copropriétaire_résident",
        "copropriétaire_bailleur",
        "locataire",
        "mandataire",
        "syndic",
    ]
    /// La longueur minimale d'un nouveau mot de passe (`LONGUEUR_MIN_MOT_DE_PASSE`, serveur).
    static let longueurMinimaleMotDePasse = 8
    /// Le `detail.code` du 403 d'un compte au mot de passe temporaire (`MOTIF`, serveur, #377).
    static let motifMotDePasseAChanger = "mot_de_passe_a_changer"
}
