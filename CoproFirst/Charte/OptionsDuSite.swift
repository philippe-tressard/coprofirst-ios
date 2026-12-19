// GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.
// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
//
// swift-format-ignore-file
// Source : philippe-tressard/coprofirst v3.158.1 (commit 925440f85fe1ccfb70c65ce4d4ae7b6ffbacff13), front/src/lib/tickets.ts (OPTIONS_TICKET), options-publication.ts (OPTIONS_PUBLICATION).

/// Les options de mise en avant d'une affaire, comme le site les nomme.
enum OptionsDuSite {
    /// Une option : la clé (le champ de `TicketUpdate`), le verbe, l'état actif, et ce
    /// qu'elle fait.
    struct Option: Hashable, Sendable {
        let cle: String
        let action: String
        let etat: String
        let aide: String
    }

    /// Dans l'ordre du site.
    static var affaire: [Option] {
        [
            Option(
                cle: "epingle",
                action: Langue.texte("Épingler"),
                etat: Langue.texte("Épinglé"),
                aide: Langue.texte("Reste en tête du fil d’activité.")),
            Option(
                cle: "urgente",
                action: Langue.texte("Marquer urgent"),
                etat: Langue.texte("Urgent"),
                aide: Langue.texte("Un bord rouge sur la carte.")),
        ]
    }
}
