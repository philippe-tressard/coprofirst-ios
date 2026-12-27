// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

/// Les statuts d'un compte (`statut` servi) dont l'app distingue l'affichage.
enum StatutDuCompte {
    static let locataire = "locataire"
    /// Copropriétaire qui HABITE son lot.
    static let coproprietaireResident = "copropriétaire_résident"  // langue : code servi, pas un texte
    /// Copropriétaire qui LOUE son lot.
    static let coproprietaireBailleur = "copropriétaire_bailleur"  // langue : code servi, pas un texte
}
