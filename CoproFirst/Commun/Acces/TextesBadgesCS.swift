// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Les mots de l'onglet, repris du site (`BadgesCopropriete.svelte`).
enum TextesBadgesCS {
    static var recherche: String { Langue.texte("4521, Dupont, appartement 12…") }
    static var type: String { Langue.texte("Type") }
    static var tous: String { Langue.texte("Tous") }
    static var erreurTitre: String { Langue.texte("Impossible d’afficher les badges") }
    static var videTitre: String { Langue.texte("Aucun badge enregistré") }
    static var videMessage: String {
        Langue.texte("Les badges apparaissent ici une fois l’import Excel résolu, ou déclarés par leurs porteurs.")
    }
    static var aucunResultat: String { Langue.texte("Aucun badge ne correspond à cette recherche.") }
    static var sansCompte: String { Langue.texte("Sans compte") }
    static var prestataire: String { Langue.texte("Prestataire") }
    static var exceptionCS: String { Langue.texte("Exception CS") }
    static var commentaire: String { Langue.texte("Commentaire") }
    static var pourLOccupant: String { Langue.texte("Pour l’occupant :") }
    /// Le porteur que le serveur nomme « — » (`TableParcAcces.svelte`, #929).
    static var porteurNonRenseigne: String { Langue.texte("Porteur non renseigné") }
    /// Le porteur tel que la liste le NOMME : un tiret seul se lirait comme un oubli de l'écran. La recherche
    /// lit ces mots-là, ceux qu'on a sous les yeux (#937).
    static func porteur(_ nom: String) -> String { nom == FormatsDuSite.tiret ? porteurNonRenseigne : nom }

    /// Ce que détient un porteur, badges et télécommandes confondus ; le français ne varie pas, l'anglais si.
    static func acces(_ n: Int) -> String { Langue.texte("\(n) accès") }

    /// « Modifié le 18/12/2026 par Prénom NOM » (le site, en infobulle), ou « Modifié le 18/12/2026 » quand
    /// l'auteur n'est pas connu (accès modifié avant le 18/12/2026) ; rien sans date servie (#719).
    static func modification(le date: Date?, par auteur: String?) -> String? {
        guard let date else { return nil }
        let quand = FormatsDuSite.dateCourte(date)
        guard let auteur else { return TextesAcces.modifieLe(quand) }
        return Langue.texte("Modifié le \(quand) par \(auteur)")
    }

    /// L'indication de l'en-tête d'un encart d'écarts (`EnTeteDepliable`).
    static var deplierEcarts: String { Langue.texte("Déplie les écarts") }
    static var replierEcarts: String { Langue.texte("Replie les écarts") }

    /// Le compte d'un encart replié : « 1 constat », « 3 constats ».
    static func constats(_ n: Int) -> String {
        let nombre = FormatsDuSite.nombre(n)
        return n > 1 ? Langue.texte("\(nombre) constats") : Langue.texte("\(nombre) constat")
    }

    /// Le titre de l'encart des écarts d'un type d'accès (`ConstatsBadges.svelte`).
    static func ecarts(_ type: TypeAcces) -> String {
        switch type {
        case .vigik: Langue.texte("Écarts entre les badges et leurs lots")
        case .telecommande: Langue.texte("Écarts entre les télécommandes et leurs accès fixes")
        }
    }

    static func compte(_ n: Int, sur total: Int) -> String {
        let nombre = FormatsDuSite.nombre(n)
        guard n != total else { return n > 1 ? Langue.texte("\(nombre) badges") : Langue.texte("\(nombre) badge") }
        let sur = FormatsDuSite.nombre(total)
        return n > 1 ? Langue.texte("\(nombre) badges sur \(sur)") : Langue.texte("\(nombre) badge sur \(sur)")
    }

    static let exempleSquelette = AccesDuParc(
        type: .vigik, numero: 0, code: "0000",
        porteurNom: "Prénom Nom",  // langue : squelette masqué (redacted), jamais lu
        porteurRang: 0, porteurId: nil,
        lotLibelle: "Logement 00",  // langue : squelette masqué (redacted), jamais lu
        statut: "actif", chezLocataire: false)
}
