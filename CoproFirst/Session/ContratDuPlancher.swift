// GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.
// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
//
// swift-format-ignore-file
// Source : philippe-tressard/coprofirst v4.70.0 (commit 7819bb487e89d4947570fe8c4234dc23a1d8511a), openapi.json de la release (info.version).

/// Le contrat du PLANCHER : celui sur lequel l'app se génère (`scripts/generateurs/_plancher.py`).
extension VersionContrat {
    /// Une installation qui sert un contrat plus ancien ne se décode plus : la découverte
    /// le dit (« cette résidence doit être mise à jour »), au lieu d'une erreur muette.
    static let plancher = VersionContrat(4, 41, 0)

    /// Au-dessus du plancher : l'accueil d'un arrivant partagé sur le groupe — servi depuis v4.75.0 (contrat 4.44.0).
    static let accueilAuGroupe = VersionContrat(4, 44, 0)

    /// Au-dessus du plancher : le nom du bailleur sur les baux du conseil — servi depuis v4.78.0 (contrat 4.46.0).
    static let bailleurAuConseil = VersionContrat(4, 46, 0)

    /// Au-dessus du plancher : l'inscrit d'une fiche de l'annuaire relié par le prénom et le nom (lu dès v4.80.0) — servi depuis v4.82.0 (contrat 4.48.0).
    static let inscritParPrenom = VersionContrat(4, 48, 0)

    /// Au-dessus du plancher : les clés et le matériel de la copropriété — servi depuis v4.79.0 (contrat 4.47.0).
    static let materielEtCles = VersionContrat(4, 47, 0)

    /// Au-dessus du plancher : le périmètre du rangement d'un objet — servi depuis v4.91.0 (contrat 4.56.0).
    static let rangementParPerimetre = VersionContrat(4, 56, 0)

    /// Au-dessus du plancher : le retrait de sa photo de profil — servi depuis v4.76.0 (contrat 4.45.0).
    static let retraitPhoto = VersionContrat(4, 45, 0)

    /// Au-dessus du plancher : les deux locataires d'un lot et les locataires successifs — servi depuis v4.71.0 (contrat 4.42.0).
    static let secondsLocataires = VersionContrat(4, 42, 0)
}
