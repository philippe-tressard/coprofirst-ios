// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import Observation

/// Où en est la TV (#218, #443) : l'entrée (lot 2), l'appairage, puis la diffusion du Fil du
/// compte (lot 3). L'étape se DÉDUIT de deux faits — une résidence reconnue, un appairage
/// gardé — et ne se range nulle part ailleurs.
@MainActor @Observable
final class HallTV {
    enum Etape: Equatable {
        case entree
        case appairage(Installation)
        case diffusion(MemoireEcran.Appairage)
    }

    let entree: EntreeTV
    let service: any ServiceFilDuHall
    private let memoire: MemoireEcran
    private(set) var appaire: MemoireEcran.Appairage?
    /// Les pages vues de la TV d'un compte (#456) : à son appairage, s'il les accepte
    /// (`MemoireEcran.Appairage.mesurable`) ; l'API simulée n'envoie rien.
    @ObservationIgnored let audience: MesureAudience<MemoireEcran.Appairage>

    init(entree: EntreeTV = EntreeTV(), service: any ServiceFilDuHall = ServiceEcranAPI(), memoire: MemoireEcran) {
        self.entree = entree
        self.service = service
        self.memoire = memoire
        appaire = memoire.lire()
        audience = MesureAudience(
            service: service as? any ServiceAudience<MemoireEcran.Appairage>, appareil: .deCetAppareil)
        audience.courante = { [weak self] in self?.appaire }
        // Un écran de hall gardé d'avant la coupure (#464) : son jeton ne lit plus rien. Il
        // s'oublie, et la même résidence redemande un code — celui de la TV du compte.
        if appaire == nil, let residence = memoire.perime() {
            memoire.oublier()
            entree.reprendre(residence)
        }
    }

    var etape: Etape {
        if let appaire { return .diffusion(appaire) }
        if let residence = entree.residence { return .appairage(residence) }
        return .entree
    }

    /// La palette de ce que l'écran montre : celle de la résidence dès qu'il y en a une.
    var residence: Installation? { appaire?.residence ?? entree.residence }

    /// Le code est confirmé : la TV garde son accès, puis diffuse.
    func appairer(_ residence: Installation, jeton: JetonMasque) {
        let appairage = MemoireEcran.Appairage(residence: residence, jeton: jeton)
        memoire.ranger(appairage)
        appaire = appairage
    }

    /// La version servie relue à l'entrée en diffusion (#456) : l'appairage garde la résidence du
    /// jour où il s'est fait, et une TV appairée sous 2.19.0 resterait muette après la mise à jour
    /// du serveur (`MesureDeLaTV`, `sert(.plancher)`). Seule la version change — ni la palette ni le reste de ce
    /// que la diffusion montre ; sans réseau, ce qu'on gardait reste.
    func relireLaVersion() async {
        guard let avant = appaire, let lue = await entree.relire(avant.residence),
            lue.versionContrat != avant.residence.versionContrat, appaire == avant
        else { return }
        var residence = avant.residence
        residence.versionContrat = lue.versionContrat
        let neuf = MemoireEcran.Appairage(residence: residence, jeton: avant.jeton)
        memoire.ranger(neuf)
        appaire = neuf
    }

    /// Le serveur ne reconnaît plus le jeton (la TV retirée dans Mes TV, ou échue), ou on l'a
    /// désappairée (lot 5) : la TV oublie son accès et affiche un nouveau code, pour la même
    /// résidence.
    func retirer() {
        guard let appaire else { return }
        audience.oublier()
        memoire.oublier()
        entree.reprendre(appaire.residence)
        self.appaire = nil
    }
}
