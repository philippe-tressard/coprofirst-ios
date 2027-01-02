// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Les onglets que l'écran de « Ma résidence » sait rendre. Leurs libellés, leur ordre
/// et leurs réserves ne s'écrivent pas ici : ils viennent de la table GÉNÉRÉE des
/// onglets du site (`OngletsDuSite`, #30), lue par `OngletsResidence.ouverts`.
enum OngletResidence: String, Sendable {
    case fiche, carnet, reglement
}

enum OngletsResidence {
    /// L'identifiant de la page dans `pages.ts`, nommé une fois (`CheminDuSite`, #454).
    static let page = CheminDuSite.pageResidence

    /// Les onglets que ce compte ouvre (`OngletsDuSite.ouverts`, la règle du site),
    /// plus le masquage qui dépend des DONNÉES : l'administration n'a pas ouvert
    /// l'assistant aux copropriétaires (`accesReglement == false`). Tant qu'elle n'a pas
    /// répondu (`nil`), l'onglet reste, comme sur le site.
    static func ouverts(_ droits: DroitsOnglet, accesReglement: Bool?) -> [OngletDuSite] {
        OngletsDuSite.ouverts(page: page, droits: droits).filter { onglet in
            guard let rendu = OngletResidence(rawValue: onglet.id) else { return false }
            return rendu != .reglement || accesReglement != false
        }
    }
}

/// Les textes de la Fiche — écrits une fois, comme le site les écrit, résolus dans la langue
/// appliquée à chaque lecture (#540).
enum TextesResidence {
    static var copropriete: String { Langue.texte("Copropriété") }
    static var aucunePhoto: String { Langue.texte("Aucune photo") }
    static var nonConfiguree: String { Langue.texte("Résidence non configurée") }
    static var nonConfigureeDetail: String {
        Langue.texte("Les informations de la résidence ne sont pas encore disponibles.")
    }
    /// Sous le titre du bandeau d'une rubrique illisible (`SectionDocuments.svelte`), à la place de son compte.
    static var chargementImpossible: String { Langue.texte("Chargement impossible") }
    static var adresse: String { Langue.texte("Adresse") }
    static var immatriculation: String { Langue.texte("N° immatriculation") }
    static var lotsPrincipaux: String { Langue.texte("Lots d'habitation, commerces et bureaux") }
    static var lotsTotal: String { Langue.texte("Lots au total") }
    static var assurance: String { Langue.texte("🛡️ Assurance") }
    static var syndic: String { Langue.texte("🏢 Syndic") }
    static var composition: String { Langue.texte("Composition") }
    static var regles: String { Langue.texte("📋 Règles & Recommandations") }
    static var reglesVide: String { Langue.texte("Aucune règle ajoutée.") }
    static var plans: String { Langue.texte("🗺️ Plans") }
    static var plansVide: String { Langue.texte("Aucun plan ajouté.") }
    static var reglement: String { Langue.texte("📖 Règlement de copropriété") }
    static var reglementVide: String { Langue.texte("Aucun règlement ajouté.") }
    static var comptesRendus: String { Langue.texte("📋 Comptes-rendus d'AG") }
    static var comptesRendusVide: String { Langue.texte("Aucun compte-rendu ajouté.") }
    static var diagnostics: String { Langue.texte("🔍 Diagnostics et Contrôles Réglementaires") }
    static var diagnosticsVide: String { Langue.texte("Aucun diagnostic réglementaire disponible.") }
    static var synthese: String { Langue.texte("💡 Synthèse") }
    static var annexes: String { Langue.texte("Annexes") }

    /// « — échéance 12/03/2027 (reconduit tacitement) » (`echeance`, FicheResidence).
    static func echeance(_ date: Date?, reconduit: Bool) -> String {
        guard let date else { return "" }
        let jour = FormatsDuSite.dateCourte(date)
        let echeance =
            reconduit ? Langue.texte("échéance \(jour) (reconduit tacitement)") : Langue.texte("échéance \(jour)")
        return Separateur.tiret + echeance
    }

    /// « — mandat jusqu'au … » ou « — mandat échu depuis le … » (`mandat`) : un
    /// mandat ne se reconduit pas, échu il appelle une AG.
    static func mandat(_ date: Date?, echu: Bool) -> String {
        guard let date else { return "" }
        let jour = FormatsDuSite.dateCourte(date)
        return Separateur.tiret
            + (echu ? Langue.texte("mandat échu depuis le \(jour)") : Langue.texte("mandat jusqu'au \(jour)"))
    }
}
