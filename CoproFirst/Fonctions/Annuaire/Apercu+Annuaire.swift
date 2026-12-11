// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

// Un aperçu : ce qu'une copropriété aurait saisi, inventé — il ne se traduit pas (#540).
extension Apercu {
    /// Un annuaire inventé : des prénoms et des noms qui n'appartiennent à personne.
    static let annuaire = Annuaire(
        cs: .init(
            agAnnee: 2026, agDate: "2026-06-12",
            membres: [
                .init(
                    id: 1, genre: "Mme", prenom: "Alix", nom: "Exemple", batimentNom: "A", estGestionnaireSite: true,
                    estPresident: true),
                .init(id: 2, genre: "M.", prenom: "Basile", nom: "Fictif", batimentNom: "A"),
                .init(id: 3, genre: "Mme", prenom: "Céleste", nom: "Inventé", batimentNom: "B"),
                .init(id: 4, genre: "M.", prenom: "Désiré", nom: "Modèle", batimentNom: nil),
            ]),
        syndic: .init(
            nomSyndic: "Cabinet Exemple Gestion", adresse: "1 place de l'Exemple, 00000 Ville-Exemple",
            siteWeb: "https://syndic.example.com",
            membres: [
                .init(
                    id: 10, genre: "Mme", prenom: "Elsa", nom: "Gestion", fonction: "Gestionnaire de copropriété",
                    email: "gestion@syndic.example.com", telephone: "01 99 00 00 01, 01 99 00 00 02",
                    estPrincipal: true),
                .init(
                    id: 11, genre: "M.", prenom: "Firmin", nom: "Compta", fonction: "Comptabilité",
                    email: "compta@syndic.example.com", telephone: "01 99 00 00 03"),
            ]),
        whatsappUrl: "https://chat.whatsapp.com/exemple")
}
