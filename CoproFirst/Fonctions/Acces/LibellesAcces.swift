// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Les libellés de « Mes lots & accès » : ceux des tables GÉNÉRÉES (`Genere/`), toutes
/// lues dans `tables-clients.json` de la release (#227).
///
/// ⚠️ Aucune RÈGLE du site n'est recopiée ici (`lotTypeLabel`, `etageLabel`,
/// `nomAffiche`…, `standards/09` §8) : l'écran montre la donnée brute, lisible, et
/// coprofirst#2507 demande à l'API de servir les libellés calculés.
enum LibellesAcces {
    static func statutAcces(_ code: String) -> LibelleTeinte {
        TablesAcces.statutsAcces[code] ?? .brut(ReplisServis.etat)
    }
    static func statutBail(_ code: String) -> LibelleTeinte {
        TablesAcces.statutsBail[code] ?? .brut(ReplisServis.etat)
    }
    static func statutObjet(_ code: String) -> LibelleTeinte {
        TablesAcces.statutsObjet[code] ?? .brut(ReplisServis.etat)
    }

    static func typeObjet(_ code: String) -> String {
        ReplisServis.libelle(code, dans: TablesAcces.typesObjet, repli: ReplisServis.type)
    }

    static func typeAcces(_ code: String) -> String {
        TablesAcces.typesAcces.first { $0.code == code }?.libelle ?? ReplisServis.type
    }
}

extension LotDuCompte {
    /// Le type du lot : le libellé que l'API calcule (`libelle_type_complet`, contrat
    /// 1.5.0 — « Appartement – T3 »), sinon la donnée brute (« appartement T3 ») ;
    /// `lotTypeLabel` n'est jamais recopié.
    var typeLu: String {
        if let servi = libelleTypeComplet, !servi.isEmpty { return servi }
        let morceaux = [type, typeAppartement].compactMap { $0 }.filter { !$0.isEmpty }
        return morceaux.isEmpty ? FormatsDuSite.tiret : morceaux.joined(separator: " ")
    }

    /// La vignette du lot d'un bail : son nom courant (« Local à vélos », #761), sinon la nature servie
    /// (« Logement », « Cave », « Parking »), sinon son type.
    var natureLue: String { nomCourant ?? libelleNature?.nulSiVide ?? typeLu }

    /// L'étage : le libellé que l'API calcule (`etage_libelle` — « 2ème », « RDC »),
    /// sinon le nombre brut ; `etageLabel` n'est jamais recopié.
    var etageLu: String? {
        if let servi = etageLibelle, !servi.isEmpty { return servi }
        return etage.map(String.init)
    }
}
