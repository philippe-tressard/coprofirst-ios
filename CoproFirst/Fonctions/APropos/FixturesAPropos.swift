// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

#if DEBUG
// Une chaîne JSON ne se coupe pas, et le juge des données simulées (`verifier-fixtures.py`)
// lit le JSON tel qu'écrit, sans continuation de ligne Swift.
// swiftlint:disable line_length
/// Ce que l'API simulée sert aux pages légales (GET /config/legal/{cle}) : une résidence qui a
/// publié la traduction de sa politique, pas celle de ses mentions.
enum FixturesAPropos {
    typealias Reponse = FixturesAcces.Reponse

    static let mentions = #"""
        {"cle": "mentions_legales", "langue": "fr", "langue_interface": "fr", "html": "<h2>Éditeur</h2><p>Le site de la résidence est édité par le syndicat des copropriétaires de la résidence de démonstration.</p><h2>Hébergement</h2><p>Serveur auto-hébergé dans la résidence.</p>"}
        """#

    static let mentionsSansTraduction = #"""
        {"cle": "mentions_legales", "langue": "fr", "langue_interface": "en", "avis": "This text is not yet available in English: here is the French version.", "html": "<h2>Éditeur</h2><p>Le site de la résidence est édité par le syndicat des copropriétaires de la résidence de démonstration.</p><h2>Hébergement</h2><p>Serveur auto-hébergé dans la résidence.</p>"}
        """#

    static let confidentialite = #"""
        {"cle": "politique_confidentialite", "langue": "fr", "langue_interface": "fr", "html": "<h2>Responsable de traitement</h2><p>Le syndicat des copropriétaires, représenté par son syndic.</p><h2>Vos droits</h2><p>Accès, rectification, effacement : écrivez au conseil syndical.</p>"}
        """#

    static let confidentialiteTraduite = #"""
        {"cle": "politique_confidentialite", "langue": "en", "langue_interface": "en", "fait_foi": "fr", "avis": "Courtesy translation: the French version prevails.", "lien_version_qui_fait_foi": "Read the French version", "html": "<h2>Data controller</h2><p>The co-owners' association, represented by its managing agent.</p><h2>Your rights</h2><p>Access, rectification, erasure: write to the residents' council.</p>"}
        """#
    // swiftlint:enable line_length

    /// Chaque réponse et le schéma de sa route, pour le juge (`scripts/verifier-fixtures.py`).
    static let parSchema: [Reponse] = [
        Reponse(nom: "mentions", schema: "TexteLegalServi", json: mentions),
        Reponse(nom: "mentionsSansTraduction", schema: "TexteLegalServi", json: mentionsSansTraduction),
        Reponse(nom: "confidentialite", schema: "TexteLegalServi", json: confidentialite),
        Reponse(nom: "confidentialiteTraduite", schema: "TexteLegalServi", json: confidentialiteTraduite),
    ]

    /// La réponse à cette clé et à cette langue, par le MÊME branchement que le service réel.
    static func texteLu(_ cle: CleLegale, langue: String) throws -> TexteLegal? {
        let anglais = langue == Langue.en.rawValue
        let json =
            switch cle {
            case .mentions: anglais ? mentionsSansTraduction : mentions
            case .confidentialite: anglais ? confidentialiteTraduite : confidentialite
            }
        return TexteLegal(try Relecture.generee(Components.Schemas.TexteLegalServi.self, json: json))
    }
}
#endif
