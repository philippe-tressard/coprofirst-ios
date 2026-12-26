// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Le chemin, sur le site, de l'écran que l'app montre (coprofirst#2726) : ce que le site
/// enregistre (`window.location.pathname`, et `<chemin>#<onglet>` pour un onglet,
/// `trackTabView`). Les pages des deux clients coïncident ainsi au tableau de bord.
///
/// Ici, ce qui ne lit rien d'autre — les trois cibles le compilent. Une page du menu se lit
/// dans la table GÉNÉRÉE (`CheminDuSite+Pages`, iPhone et Apple TV), jamais écrite ici ; les
/// écrans propres à l'iPhone sont dans `PageVue.swift`.
enum CheminDuSite {
    /// Un onglet d'une page : `/admin#telemetry`, comme `trackTabView` du site.
    static func onglet(_ onglet: String, de route: String) -> String { "\(route)#\(onglet)" }

    /// Le profil n'a pas d'entrée de menu (`href: null` dans `pages.ts`), donc pas de
    /// route générée : celle du site, `routes/(app)/profil`.
    static let profil = "/profil"

    /// La cloche non plus (`notifications`, `href: null`) : la route du site,
    /// `routes/(app)/notifications` — celle que note la montre (#456), comme celle de Wear OS
    /// (coprofirst-android#434).
    static let notifications = "/notifications"

    /// La politique de confidentialité, hors du menu : la route du site,
    /// `routes/politique-de-confidentialite` — le lien du Profil (#606).
    static let politiqueDeConfidentialite = "/politique-de-confidentialite"

    /// La page où l'administrateur enregistre sa passkey, hors du menu : la route du site,
    /// `routes/auth/passkey-obligatoire` — la porte de la passkey à enregistrer (#742).
    static let passkeyObligatoire = "/auth/passkey-obligatoire"

    /// « Demander l'accès » et « Mot de passe oublié ? » de la connexion, hors du menu : les routes du site,
    /// `routes/auth/inscription` et `routes/auth/mot-de-passe-oublie` (#822).
    static let inscription = "/auth/inscription"
    static let motDePasseOublie = "/auth/mot-de-passe-oublie"

    /// La page qui présente la passkey pour l'app, hors du menu : la route du site,
    /// `routes/auth/connexion-app` (coprofirst#3905, #804).
    static let connexionApp = "/auth/connexion-app"
}
