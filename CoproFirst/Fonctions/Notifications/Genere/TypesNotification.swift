// GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.
// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
//
// swift-format-ignore-file
// Source : philippe-tressard/coprofirst v3.135.0 (commit b5acee75545bc897cfed675ffe2ed1a434282c14), api/app/utils/types_notification.py#TYPES_NOTIFICATION, api/app/utils/types_notification.py#TYPE_PAR_DEFAUT (constantes-clients.json).
// swiftlint:disable line_length

/// Ce que la cloche montre de chaque type d'alerte (coprofirst#2802, #226).
enum TypesNotification {
    /// Par type d'alerte (`NotificationRecue.type`) : son pictogramme et son libellé.
    static var parType: [String: TypeNotification] {
        [
            "communaute_idee": TypeNotification(pictogramme: "lightbulb", libelle: Langue.texte("Idée")),
            "communaute_reponse": TypeNotification(pictogramme: "message-square-text", libelle: Langue.texte("Réponse")),
            "document": TypeNotification(pictogramme: "file-text", libelle: Langue.texte("Document")),
            "moderation": TypeNotification(pictogramme: "flag", libelle: Langue.texte("Modération")),
            "sondage": TypeNotification(pictogramme: "bar-chart-3", libelle: Langue.texte("Sondage")),
            "system": TypeNotification(pictogramme: "settings", libelle: Langue.texte("Système")),
            "ticket_update": TypeNotification(pictogramme: "ticket", libelle: Langue.texte("Affaire")),
            "urgence": TypeNotification(pictogramme: "zap", libelle: Langue.texte("Alerte")),
            "vigik": TypeNotification(pictogramme: "key-round", libelle: Langue.texte("Badge")),
        ]
    }

    /// Un type que l'app ne connaît pas encore.
    static var parDefaut: TypeNotification { TypeNotification(pictogramme: "bell", libelle: Langue.texte("Notification")) }
}
// swiftlint:enable line_length
