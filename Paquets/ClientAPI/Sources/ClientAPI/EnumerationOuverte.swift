// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Une énumération que le contrat de l'app OUVRE (#444, `scripts/generateurs/contrat.py`) :
/// `anyOf: [l'énumération, string]`, le motif « Open enums » de swift-openapi-generator.
///
/// Une installation plus récente que l'app peut servir une valeur qu'elle ne connaît pas
/// encore : fermée, l'énumération levait une `DecodingError` et faisait tomber la réponse
/// ENTIÈRE (le Fil pour un rattachement neuf). Ouverte, la valeur connue se lit typée
/// (`value1`), et toute valeur servie garde sa chaîne (`value2`).
///
/// Une énumération d'ENTIERS s'ouvre du même motif (`value2: Int`, #798) sans s'y conformer :
/// ce protocole dit des chaînes, et aucun écran ne lit encore la seule (l'angle d'un signe du plan).
///
/// Chaque type ouvert de chaînes s'y conforme par `Genere/EnumerationsOuvertes.swift`, GÉNÉRÉ avec le
/// contrat : aucune conformité ne s'écrit à la main.
public protocol EnumerationOuverte: Sendable {
    associatedtype Connue: RawRepresentable & Sendable where Connue.RawValue == String
    var value1: Connue? { get }
    var value2: String? { get }
    init(value1: Connue?, value2: String?)
}

extension EnumerationOuverte {
    /// La valeur servie, telle quelle — connue ou non.
    public var brute: String { value1?.rawValue ?? value2 ?? "" }

    /// Une valeur connue, comme la décoderait le client (la chaîne comprise) : pour l'API
    /// simulée et les tests.
    public static func connue(_ valeur: Connue) -> Self { Self(value1: valeur, value2: valeur.rawValue) }

    /// Une valeur à ENVOYER : seulement celle que l'app connaît, `nil` sinon — la garantie
    /// de l'énumération fermée, gardée pour ce qui part vers le serveur.
    public init?(connue brute: String) {
        guard let valeur = Connue(rawValue: brute) else { return nil }
        self = .connue(valeur)
    }
}
