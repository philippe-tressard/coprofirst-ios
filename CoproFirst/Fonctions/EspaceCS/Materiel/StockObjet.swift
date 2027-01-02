// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

// Le STOCK d'un consommable (coprofirst#4415, #927) : on en prend et on en remet, rien ne se rend. Ce qu'il
// en reste est la quantité SERVIE ; l'app n'en tient aucun compte à elle.

extension ObjetCommun {
    /// `estStock` du site.
    var estStock: Bool { nature == NatureObjet.consommable.rawValue }
}

/// « Réapprovisionner » (`FormulaireStock.svelte`) : ce qu'on AJOUTE, jamais le nouveau total — deux
/// personnes qui rangent chacune une boîte s'additionnent ainsi, au lieu que la seconde écrase la première.
struct SaisieStock: Equatable, Sendable {
    /// Ce que le stock a déjà.
    var enStock: Int
    /// `nil` : rien d'écrit, ou pas un nombre.
    var nombre: Int?

    static let limite = NatureObjet.consommable.quantites.upperBound

    /// Ce qui tient encore sous la limite du serveur.
    var max: Int { Swift.max(0, Self.limite - enStock) }
    /// Au-delà, la feuille dit la limite : un bouton gris n'apprend rien (#939).
    var tropGrand: Bool { (nombre ?? 0) > max }
    /// Ce qui part, ou `nil`.
    var ajout: Int? { nombre.flatMap { $0 >= 1 && !tropGrand ? $0 : nil } }

    /// Le nombre ENTIER qu'un champ porte ; plus long que ce qu'un entier tient, il reste trop grand.
    static func lire(_ texte: String) -> Int? {
        let propre = texte.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !propre.isEmpty, propre.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
        return Int(propre) ?? .max
    }
}

/// Les mots du stock, ceux du site.
enum TextesStock {
    static func enStock(_ n: Int) -> String { Langue.texte("\(FormatsDuSite.nombre(n)) en stock") }
    static var jEnPrends: String { Langue.texte("J’en prends") }
    static var reapprovisionner: String { Langue.texte("Réapprovisionner") }
    static var combien: String { Langue.texte("Combien en ajouter") }
    static var ajouter: String { Langue.texte("Ajouter au stock") }
    static func limite(_ n: Int) -> String {
        let max = FormatsDuSite.nombre(SaisieStock.limite)
        return Langue.texte("\(FormatsDuSite.nombre(n)) au plus : un stock ne dépasse pas \(max) pièces.")
    }
    static var quantite: String { Langue.texte("En stock") }
    static var quantiteAide: String {
        Langue.texte("Recomptez d’abord : ce total remplace le stock. Pour en ajouter, prenez « Réapprovisionner ».")
    }

    /// « J'en prends » : ce qu'il reste, tel que le serveur le REND.
    static func annoncePris(_ repere: String, reste: Int) -> String {
        reste > 0
            ? Langue.texte("\(repere) : il en reste \(FormatsDuSite.nombre(reste))")
            : Langue.texte("\(repere) : le stock est épuisé")
    }
    static func annonceEnStock(_ repere: String, _ n: Int) -> String {
        Langue.texte("\(repere) : \(FormatsDuSite.nombre(n)) en stock")
    }
}
