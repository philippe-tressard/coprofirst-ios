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
    var droits = DroitsAcces(nil)
    /// Une phrase brève après un geste (le « toast » du site) : seul l'avis la lit.
    let avis = AvisDuGeste()

    var bauxActifs: [Bail] { baux.filter(\.enCours) }
    var bauxTermines: [Bail] { baux.filter(\.termine) }

    /// Les onglets que ce compte ouvre (`OngletsDuSite.ouverts`), et « Gestion
    /// locative » masquée à qui ne la gère pas : ce masquage dépend des DONNÉES (des
    /// baux), seul l'écran le sait (`masques` de `BarreOnglets`, page `mon-lot`).
    var onglets: [OngletDuSite] {
        OngletsDuSite.ouverts(page: "mon-lot", droits: droits.onglet).filter {
            $0.id != "location" || droits.voitLocation(bauxTermines: bauxTermines.count)
        }
    }

    func charger(_ installation: Installation, avec service: any ServiceAcces, droits: DroitsAcces) async {
        self.droits = droits
        if lots.isEmpty { phase = .chargement }
        async let lus = service.mesLots(installation)
        // Le bail et les baux ne bloquent pas l'écran : le site les toaste à part.
        if droits.locataire { bail = try? await service.monBail(installation) }
        if droits.baux != nil { await relireBaux(installation, avec: service) }
        do {
            lots = try await lus
            phase = .pret
        } catch {
            phase = .erreur(ErreurService.depuis(error).phrase)
        }
    }

    /// Les baux que ce compte gère. Le conseil les lit par la route qui sert AUSSI ceux sans bailleur
    /// quand la résidence la sert (#723) — même s'il est aussi copropriétaire : c'est la lecture de la
    /// gestion locative du site ; sinon par celle du plancher. Un échec garde la liste d'avant.
    func relireBaux(_ installation: Installation, avec service: any ServiceAcces) async {
        guard let lecture = droits.baux else { return }
        if droits.conseil, installation.sert(.arrivants), let conseil = service as? any ServiceArrivants {
            baux = (try? await conseil.bauxDuConseil(installation)) ?? baux
        } else {
            baux = (try? await service.baux(installation, tous: lecture == .tous)) ?? baux
        }
    }

    func annoncer(_ texte: String) { avis.dire(texte) }
}
