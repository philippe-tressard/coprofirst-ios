// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Ce que l'utilisateur EST dans la résidence, pour choisir ce que l'écran affiche
/// et ce qu'il offre — les questions de `front/src/lib/roles.ts` (`estLocataire`…)
/// et de `stores/auth.ts` (`isCS`), appliquées au profil servi par GET /auth/me.
///
/// ⚠️ Elles disent ce qu'on AFFICHE, jamais ce qu'on autorise : le serveur tranche
/// (`auth/deps.py`), et un refus s'affiche avec sa phrase.
struct DroitsAcces: Hashable, Sendable {
    let statut: String?
    /// Ce que l'app sait déjà juger pour toutes les pages (`DroitsOnglet`, populations
    /// GÉNÉRÉES depuis le site) : locataire, conseil syndical.
    let onglet: DroitsOnglet

    init(_ profil: ProfilResidence?) {
        statut = profil?.statut
        onglet = DroitsOnglet(profil: profil)
    }

    var locataire: Bool { onglet.locataire }
    /// Copropriétaire qui LOUE son lot.
    var bailleur: Bool { statut == StatutDuCompte.coproprietaireBailleur }
    /// Copropriétaire qui HABITE son lot.
    var resident: Bool { statut == StatutDuCompte.coproprietaireResident }
    var coproprietaire: Bool { bailleur || resident }
    /// `isCS` : conseil syndical ou administration.
    var conseil: Bool { onglet.cs }

    /// L'onglet « Gestion locative » (`peutGererLocation`) : le bailleur, et l'ancien bailleur
    /// qui relit ses baux terminés — ses lots seuls, conseil compris : les baux de la résidence
    /// sont en Espace CS › Baux (#744, coprofirst#3918).
    func voitLocation(bauxTermines: Int) -> Bool {
        bailleur || (resident && bauxTermines > 0)
    }

    /// « + Nouvel accès » : POST /acces/commandes exige un lot rattaché au compte —
    /// le geste n'est offert qu'à qui en a un, et seuls SES lots sont proposés.
    func peutDemander(lots: [LotDuCompte]) -> Bool { !lots.isEmpty }
}
