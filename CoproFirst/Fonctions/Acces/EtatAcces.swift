// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Observation

/// L'état de « Mes lots & accès » : ce que la page charge une fois et que ses
/// onglets partagent — les lots du compte, le bail du locataire, les baux gérés.
@MainActor
@Observable
final class EtatAcces {
    enum Phase: Equatable {
        case chargement
        case pret
        /// Non vide = on n'a PAS pu regarder — distinct de « aucun lot » (#816 du site).
        case erreur(String)
    }

    var phase = Phase.chargement
    var lots: [LotDuCompte] = []
    var bail: BailDuLocataire?
    var baux: [Bail] = []
    /// Les badges sous chacun de ses baux (#756), en lecture : les remettre reste au site.
    let badges = BadgesDesBaux()
    var droits = DroitsAcces(nil)
    /// Une phrase brève après un geste (le « toast » du site) : seul l'avis la lit.
    let avis = AvisDuGeste()

    var bauxActifs: [Bail] { baux.enCours }

    /// Les onglets que ce compte ouvre (`OngletsDuSite.ouverts`), et « Gestion
    /// locative » masquée à qui ne la gère pas : ce masquage dépend des DONNÉES (des
    /// baux), seul l'écran le sait (`masques` de `BarreOnglets`, page `mon-lot`).
    var onglets: [OngletDuSite] {
        OngletsDuSite.ouverts(page: "mon-lot", droits: droits.onglet).filter {
            $0.id != "location" || droits.voitLocation(bauxTermines: baux.termines.count)
        }
    }

    func charger(_ installation: Installation, avec service: any ServiceAcces, droits: DroitsAcces) async {
        self.droits = droits
        if lots.isEmpty { phase = .chargement }
        async let lus = service.mesLots(installation)
        // Le bail et les baux ne bloquent pas l'écran : le site les toaste à part.
        if droits.locataire { bail = try? await service.monBail(installation) }
        if droits.coproprietaire { await relireBaux(installation, avec: service) }
        do {
            lots = try await lus
            phase = .pret
        } catch {
            phase = .erreur(ErreurService.depuis(error).phrase)
        }
        await relireLesBadges(installation, avec: service)
    }

    func relireLesBadges(_ installation: Installation, avec service: any ServiceAcces) async {
        guard !bauxActifs.isEmpty else { return }
        await badges.relire(service as? any ServiceAccesDuBail, vusPar: .bailleur, dans: installation)
    }

    /// Les baux de CE compte (`lireBaux` de `mon-lot`) : les siens, s'il est copropriétaire — le
    /// conseil compris, qui tient ceux de la résidence en Espace CS › Baux (#744, coprofirst#3918).
    /// Un échec garde la liste d'avant.
    func relireBaux(_ installation: Installation, avec service: any ServiceAcces) async {
        guard droits.coproprietaire else { return }
        baux = (try? await service.baux(installation, tous: false)) ?? baux
    }

    func annoncer(_ texte: String) { avis.dire(texte) }
}
