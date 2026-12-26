// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// La langue de l'interface (#540, chantier bilingue coprofirst#3291) : le CHOIX du compte
/// de la résidence ouverte (`langue` de `GET /auth/me`, réglé au Profil), sinon la langue de
/// l'appareil, sinon le français, comme le serveur (`utils/langue.langue_effective`).
///
/// - Le français est la langue source : les clés du catalogue (`Localizable.xcstrings`) sont
///   les phrases françaises (`standards/11` §8). L'anglais est la seule seconde langue.
/// - La langue de l'appareil est celle qu'iOS choisit pour l'app parmi celles qu'elle
///   EMBARQUE (le français et l'anglais, `CFBundleLocalizations`) : la langue de l'iPhone, ou
///   celle de l'app dans Réglages. Les tests jouent en français, forcé par leurs schémas.
/// - L'Apple TV et l'Apple Watch suivent l'appareil : elles n'ont pas de Profil.
/// - Ce que la copropriété saisit reste dans sa langue : seul ce que l'app écrit se traduit.
///
/// Un texte se résout à l'AFFICHAGE, jamais à la construction d'une valeur gardée : un
/// `static let` résolu figerait la première langue (`scripts/verifier-langue.py`).
enum Langue: String, CaseIterable, Sendable {
    case fr, en

    /// Les langues que l'app embarque, le français en tête.
    static let embarquees: [Langue] = allCases.filter { $0 == .fr || Bundle.main.localizations.contains($0.rawValue) }

    /// La langue d'iOS pour l'app, parmi celles qu'elle embarque ; le français sinon.
    static var deLAppareil: Langue {
        Bundle.main.preferredLocalizations.lazy.compactMap(Langue.init(rawValue:)).first ?? .fr
    }

    /// La langue qui s'applique : le choix du compte s'il est embarqué, sinon l'appareil.
    /// `nil` ou « » : le compte suit l'appareil (`choix_a_enregistrer` du serveur).
    static func effective(choix: String?) -> Langue {
        if let choix, let langue = Langue(rawValue: choix), embarquees.contains(langue) { return langue }
        return deLAppareil
    }

    private static let verrou = NSLock()
    /// Gardée par `verrou` : lue de tout fil (formats, textes), posée par la racine.
    nonisolated(unsafe) private static var appliquee = Langue.deLAppareil

    /// La langue appliquée, lue par `texte(_:)` et par les formats (`FormatsDuSite`).
    static var courante: Langue { verrou.withLock { appliquee } }

    /// Pose la langue appliquée — par la racine de chaque app (`.langueAppliquee`), seule.
    static func appliquer(_ langue: Langue) {
        verrou.withLock { appliquee = langue }
    }

    /// Le nom de la langue DANS cette langue — « English » se lit de qui ne lit pas
    /// « Anglais » (`ChoixLangue.svelte`) : il ne se traduit pas.
    var nom: String {
        switch self {
        case .fr: "Français"  // langue : le nom de la langue dans sa langue
        case .en: "English"  // langue : le nom de la langue dans sa langue
        }
    }

    /// Le drapeau qui précède le nom au Profil (décision de Philippe, 10/12/2026) : décoratif,
    /// VoiceOver ne lit que le nom. L'anglais prend celui du Royaume-Uni, la variante servie
    /// (`locale` en-GB). « Automatique » n'en a pas (`ChoixLangue.segment`, #815).
    var drapeau: String {
        switch self {
        case .fr: "🇫🇷"  // langue : un drapeau, rien à traduire
        case .en: "🇬🇧"  // langue : un drapeau, rien à traduire
        }
    }

    /// La locale des formats : l'anglais du Royaume-Uni (jour/mois/année, 24 h), comme le
    /// site (`LOCALES` de `front/src/lib/i18n/index.ts`) ; le fuseau reste celui de Paris.
    var locale: Locale {
        switch self {
        case .fr: Locale(identifier: "fr_FR")
        case .en: Locale(identifier: "en_GB")
        }
    }

    /// L'étiquette de la langue pour `Accept-Language` (« fr-FR », « en-GB ») : celle de sa locale.
    var enTete: String { locale.identifier.replacingOccurrences(of: "_", with: "-") }

    /// Le texte d'une ressource du catalogue dans la langue appliquée. La seule porte d'un
    /// texte qui ne passe pas par une vue (`Text`, `Button`… le lisent dans l'environnement) :
    /// `String(localized:)` seul suivrait l'appareil, jamais le choix du compte. `dans:` nomme
    /// une autre langue que l'appliquée — pour un test, qui ne touche pas la langue de l'app.
    static func texte(_ ressource: LocalizedStringResource, dans langue: Langue? = nil) -> String {
        var ressource = ressource
        ressource.locale = (langue ?? courante).locale
        return String(localized: ressource)
    }
}
