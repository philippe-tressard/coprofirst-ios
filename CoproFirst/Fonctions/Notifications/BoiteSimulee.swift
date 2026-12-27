// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

#if DEBUG
/// Les notifications de départ, inventées : aucune personne, aucune requête. L'iPhone
/// (`ServiceSimule+Notifications`) et la montre (`ClocheSimulee`, #226) partent des mêmes.
/// Chaque service simulé de l'iPhone garde les siennes dans un `MagasinSimuleCS`, qui
/// retient le service : une adresse libérée puis réemployée par un autre service (les
/// tests en créent beaucoup) ne lui rend plus la boîte d'un autre.
enum BoiteSimulee {
    static func initiale(nombre: Int?) -> [NotificationRecue] {
        let maintenant = Date()
        func il(_ heures: Double) -> Date { maintenant.addingTimeInterval(-heures * 3600) }
        // Deux d'aujourd'hui et une d'hier quelle que soit l'heure du lancement (#838).
        let minuit = Chronologie.calendrier.startOfDay(for: maintenant)
        func ceJour(_ part: Double) -> Date { minuit.addingTimeInterval(maintenant.timeIntervalSince(minuit) * part) }
        let recentes = [
            NotificationRecue(
                // Un titre sur deux lignes ET un texte coupé à trois : ensemble, le titre perdait la sienne (#834).
                id: 5, type: "ticket_update", titre: "Nouveau dossier : demande du détail des charges",
                corps: "<p>Le dossier <strong>« Fuite au 3ème étage »</strong> est passé chez le prestataire, "
                    + "qui rappelle sous huit jours pour fixer la date de sa visite et demande que l'accès "
                    + "à la gaine technique soit dégagé d'ici là.</p>",
                lue: false, urgente: false, creeLe: ceJour(0.9), lien: "/tickets/41",
                etiquettes: [
                    .init(texte: "Ascenseur", teinte: "badge-gray"), .init(texte: "Bât. A", teinte: "badge-gray"),
                ]),
            NotificationRecue(
                id: 4, type: "urgence", titre: "Coupure d'eau jeudi matin",
                // Plus de trois lignes, et sans lien : la seule dont le toucher déplie le texte (#809).
                corps: "<p>L'eau sera coupée de 8 h à 11 h dans les bâtiments A et B. Pensez à remplir une "
                    + "carafe la veille, à fermer vos robinets avant de partir et à laisser couler l'eau "
                    + "quelques minutes à la reprise, le temps qu'elle redevienne claire.</p>",
                lue: false, urgente: true, creeLe: ceJour(0.5)),
            NotificationRecue(
                id: 3, type: "sondage", titre: "Nouveau sondage",
                corps: "<p>Quel jour pour la fête des voisins ? Votre avis compte.</p>",
                lue: true, urgente: false, creeLe: minuit.addingTimeInterval(-9 * 3600), lien: "/sondages/12"),
            NotificationRecue(
                id: 2, type: "system", titre: "Compte validé",
                corps: "<p>Le conseil syndical a validé votre compte. Bienvenue !</p>",
                lue: true, urgente: false, creeLe: il(24 * 6)),
        ]
        return recentes + anciennes(max((nombre ?? 150) - recentes.count, 0), il)
    }

    /// Le volume d'un compte réel (146 alertes sur l'iPhone de Philippe, 05/11/2026) :
    /// 146 alertes plus anciennes, une sur quinze non lue — 150 en tout, 12 non lues,
    /// sauf volume demandé (`reglerNotifications`).
    private static func anciennes(_ nombre: Int, _ il: (Double) -> Date) -> [NotificationRecue] {
        // Les modèles : type (servi, `TypesNotification`), titre, corps.
        let modeles = [
            ["ticket_update", "Votre dossier avance", "<p>Un dossier que vous suivez a changé de statut.</p>"],
            ["ticket_update", "Nouvelle actualité", "<p>Le conseil syndical a publié une information.</p>"],
            ["sondage", "Sondage clôturé", "<p>Les résultats sont visibles dans la Communauté.</p>"],
            ["document", "Nouveau document", "<p>Un procès-verbal a été ajouté à la résidence.</p>"],
        ]
        return (0..<nombre).map { rang in
            let modele = modeles[rang % modeles.count]
            return NotificationRecue(
                id: 100 + rang, type: modele[0], titre: modele[1], corps: modele[2],
                lue: !rang.isMultiple(of: 15), urgente: false, creeLe: il(24 * 7 + Double(rang) * 12))
        }
    }
}
#endif
