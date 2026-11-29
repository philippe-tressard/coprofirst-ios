// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Observation

/// L'entrée de l'Apple TV dans SA résidence (#218, lot 2) : l'adresse saisie — le
/// clavier de l'iPhone s'offre à l'Apple TV — ou la démo. Ni QR, ni lien universel, ni
/// Face ID : l'Apple TV n'a pas de caméra, et tvOS ne gère ni ces liens ni la biométrie.
/// Aucun mot de passe ne part d'ici : la TV ne se connecte pas, elle est appairée depuis le
/// profil d'un compte (lot 3, #443).
@MainActor @Observable
final class EntreeTV {
    /// L'adresse en cours de saisie.
    var saisie = ""
    /// La résidence reconnue (GET /config, au plancher) — `nil` tant qu'il n'y en a pas.
    private(set) var residence: Installation?
    /// La vérification en cours, ou sa phrase d'échec — celle de l'iPhone.
    let decouverte = EtatDecouverte()
    private let service: any DecouvreInstallation

    init(service: any DecouvreInstallation = DecouverteAPI()) {
        self.service = service
    }

    /// L'adresse saisie, ramenée à `https://<hôte>` — `nil` tant qu'elle n'en est pas une :
    /// « Continuer » reste alors grisé.
    var adresseSaisie: URL? { AdresseInstallation.normaliser(saisie) }

    /// « Continuer » : la résidence de l'adresse saisie.
    func entrer() async {
        guard let adresse = adresseSaisie else { return }
        await reconnaitre(adresse)
    }

    /// « Essayer la démo » : la démonstration de CoproFirst, écrite dans l'app.
    func entrerEnDemo() async {
        guard let adresse = AdresseInstallation.normaliser(ContenuVitrine.adresseDemo) else { return }
        await reconnaitre(adresse)
    }

    /// « Changer de résidence » : retour à la saisie, l'adresse d'avant pré-remplie.
    func changer() {
        if let residence { saisie = AdresseInstallation.enSaisie(residence.adresse) }
        residence = nil
        decouverte.signaler(nil)
    }

    /// `GET /config` relu pour une résidence déjà appairée (`HallTV.relireLaVersion`, #456) ;
    /// `nil` sans réseau ou sur un refus : on garde ce qu'on avait.
    func relire(_ residence: Installation) async -> Installation? {
        try? await service.decouvrir(residence.adresse)
    }

    /// La relecture de `GET /config` qui suit une reprise (`reprendre`) — attendue par les tests.
    private(set) var actualisation: Task<Void, Never>?

    /// La résidence d'une TV retirée (lot 3) : l'appairage reprend, sans nouvelle saisie. Elle
    /// a pu changer depuis l'appairage — un écran de hall coupé par un serveur passé à 2.18.0
    /// (coprofirst#3185) doit dire de saisir le code depuis l'iPhone, plus l'Espace CS : sa
    /// configuration se relit ; sans réseau, celle qu'on gardait reste.
    func reprendre(_ residence: Installation) {
        self.residence = residence
        decouverte.signaler(nil)
        actualisation?.cancel()
        actualisation = Task { [service] in
            guard let lue = try? await service.decouvrir(residence.adresse), !Task.isCancelled,
                self.residence?.adresse == residence.adresse
            else { return }
            self.residence = lue
        }
    }

    private func reconnaitre(_ adresse: URL) async {
        guard !decouverte.enCours else { return }
        residence = await decouverte.decouvrir(adresse, avec: service)
    }
}
