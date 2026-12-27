// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

/// Le bail que la fiche d'un locataire prépare, d'après ce qu'il a déclaré (`lienDuBail` du site, #837) :
/// Espace CS › Baux ouvre son formulaire rempli, que le conseil relit avant d'enregistrer.
struct BailAPreparer: Hashable, Sendable {
    let locataire: CompteLocataire
    /// Le lot retrouvé, s'il y en a un.
    var lot: Int?
    /// AAAA-MM-JJ : le début du bail déclaré.
    var entree: String?
}

/// Le compte d'un locataire inscrit : ses coordonnées se lisent de son compte, elles ne se saisissent pas.
struct CompteLocataire: Hashable, Sendable {
    let id: Int
    let nom: String
}
