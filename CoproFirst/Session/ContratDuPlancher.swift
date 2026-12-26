// GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.
// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
//
// swift-format-ignore-file
// Source : philippe-tressard/coprofirst v4.5.0 (commit a5eb984788c2c9813f3bdf3cf998c069c5eaea19), openapi.json de la release (info.version).

/// Le contrat du PLANCHER : celui sur lequel l'app se génère (`scripts/generateurs/_plancher.py`).
extension VersionContrat {
    /// Une installation qui sert un contrat plus ancien ne se décode plus : la découverte
    /// le dit (« cette résidence doit être mise à jour »), au lieu d'une erreur muette.
    static let plancher = VersionContrat(3, 16, 0)

    /// Au-dessus du plancher : les badges d'un bail, confiés par le conseil, et leur historique — servi depuis v4.25.0 (contrat 3.36.0).
    static let accesDuBail = VersionContrat(3, 36, 0)

    /// Au-dessus du plancher : le locataire qui emménage, enregistré par le conseil — servi depuis v4.9.0 (contrat 3.19.0).
    static let arrivants = VersionContrat(3, 19, 0)

    /// Au-dessus du plancher : l'alerte lue pour la bannière du téléphone — servi depuis v4.42.0 (contrat 4.17.0).
    static let avertissement = VersionContrat(4, 17, 0)

    /// Au-dessus du plancher : les badges sous chaque bail, et sa date d'entrée facultative — servi depuis v4.28.0 (contrat 3.41.0).
    static let badgesDesBaux = VersionContrat(3, 41, 0)

    /// Au-dessus du plancher : le message de bienvenue d'un locataire, publié par le conseil — servi depuis v4.27.0 (contrat 3.38.0).
    static let bienvenue = VersionContrat(3, 38, 0)

    /// Au-dessus du plancher : la connexion de l'app par le navigateur — servi depuis v4.45.0 (contrat 4.20.0).
    static let connexionApp = VersionContrat(4, 20, 0)

    /// Au-dessus du plancher : les fiches des personnes et des lots, au conseil — servi depuis v4.30.0 (contrat 4.4.0).
    static let fiches = VersionContrat(4, 4, 0)

    /// Au-dessus du plancher : l'historique d'un bail, et tous les baux du locataire — servi depuis v4.31.0 (contrat 4.5.0).
    static let historiqueDuBail = VersionContrat(4, 5, 0)

    /// Au-dessus du plancher : sa propre fiche et son PDF — servi depuis v4.38.0 (contrat 4.14.0).
    static let maFiche = VersionContrat(4, 14, 0)

    /// Au-dessus du plancher : le plan de l'étage de ses lots — servi depuis v4.37.0 (contrat 4.12.0).
    static let mesNiveaux = VersionContrat(4, 12, 0)

    /// Au-dessus du plancher : le nom d'un lot par sa porte ou sa place, plus par le numéro de l'acte — servi depuis v4.30.0 (contrat 4.4.0).
    static let nomDuLot = VersionContrat(4, 4, 0)

    /// Au-dessus du plancher : la connexion par passkey — servi depuis v4.10.0 (contrat 3.20.0).
    static let passkeys = VersionContrat(3, 20, 0)

    /// Au-dessus du plancher : un badge du lot confié à une personne extérieure — servi depuis v4.7.0 (contrat 3.18.0).
    static let personneExterieure = VersionContrat(3, 18, 0)

    /// Au-dessus du plancher : le plan des lots du conseil — servi depuis v4.37.0 (contrat 4.12.0).
    static let planDuConseil = VersionContrat(4, 12, 0)

    /// Au-dessus du plancher : la proposition de reclassement d'un dossier Bug — servi depuis v4.6.0 (contrat 3.17.0).
    static let reclassement = VersionContrat(3, 17, 0)

    /// Au-dessus du plancher : rendre un lot loué, le retirer, et commenter un bail — servi depuis v4.43.0 (contrat 4.18.0).
    static let retourDeLot = VersionContrat(4, 18, 0)
}
