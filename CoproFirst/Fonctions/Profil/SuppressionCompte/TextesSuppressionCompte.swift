// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Les mots de « Supprimer mon compte », au mot près ceux du site (`SuppressionCompte.svelte`, coprofirst v4.67.0)
/// et de l'Android : acceptés par Philippe, ils ne se reformulent pas (#875).
enum TextesSuppressionCompte {
    static var titre: String { Langue.texte("Supprimer mon compte") }
    static var demander: String { Langue.texte("Demander la suppression de mon compte") }
    static var immediate: String {
        Langue.texte("La suppression est prise en compte immédiatement, sans retour arrière.")
    }
    static var raison: String { Langue.texte("Raison (facultatif)") }
    static var nonPrecisee: String { Langue.texte("Non précisée") }
    static var commentaire: String { Langue.texte("Commentaire (facultatif)") }
    static var motif: String { Langue.texte("Motif (facultatif)") }
    static var transmis: String {
        Langue.texte("La raison et le commentaire sont transmis au gestionnaire du site, sans votre nom.")
    }
    static var confirmer: String { Langue.texte("Supprimer définitivement mon compte") }
    /// À la connexion, une fois le compte effacé.
    static var supprime: String { Langue.texte("Votre compte a été supprimé.") }
    static var demonstration: String { Langue.texte("Démonstration : le compte est conservé.") }
}
