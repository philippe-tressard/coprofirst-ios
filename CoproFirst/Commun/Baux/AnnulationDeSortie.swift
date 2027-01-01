// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import SwiftUI

/// L'annulation d'une sortie enregistrée d'avance (coprofirst#4132, #832) : le bailleur par sa route, le conseil
/// par la sienne.
protocol ServiceAnnulationDeSortie: Sendable {
    func annulerSortie(bail: Int, vuPar lecteur: LecteurDuBail, dans installation: Installation) async throws
}

extension ServiceAPI: ServiceAnnulationDeSortie {
    func annulerSortie(bail: Int, vuPar lecteur: LecteurDuBail, dans installation: Installation) async throws {
        switch lecteur {
        case .bailleur:
            let sortie = try await appeler {
                try await client(installation.adresse).postBailleurBauxBailIdAnnulerSortie(path: .init(bailId: bail))
            }
            switch sortie {
            case .ok: return
            case .unprocessableContent: throw ErreurService.inattendue(422)
            case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
            }
        case .conseil:
            let sortie = try await appeler {
                try await client(installation.adresse).postBailleurArrivantsBailIdAnnulerSortie(
                    path: .init(bailId: bail))
            }
            switch sortie {
            case .ok: return
            case .unprocessableContent: throw ErreurService.inattendue(422)
            case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
            }
        }
    }
}

#if DEBUG
extension ServiceSimule: ServiceAnnulationDeSortie {
    func annulerSortie(bail: Int, vuPar lecteur: LecteurDuBail, dans installation: Installation) async throws {
        try await Task.sleep(for: .milliseconds(300))
        try BauxSimules.partage.annulerSortie(bail: bail, aujourdhui: FormatsDuSite.jourISO(maintenant))
    }
}
#endif

/// « Annuler la sortie » d'UN écran de baux : offert seulement si la résidence le sert ; le refus (409) se dit
/// avec les mots du serveur. Sans confirmation, comme le site : le bail reprend tel quel.
@MainActor
struct AnnulationDeSortie {
    private let service: any ServiceAnnulationDeSortie
    private let lecteur: LecteurDuBail
    private let installation: Installation
    private let avis: AvisDuGeste
    private let apres: () async -> Void

    init?(
        _ service: any ServiceCoproFirst, vuPar lecteur: LecteurDuBail, dans installation: Installation,
        avis: AvisDuGeste, apres: @escaping () async -> Void
    ) {
        guard installation.sert(.plancher), let service = service as? any ServiceAnnulationDeSortie else {
            return nil
        }
        self.service = service
        self.lecteur = lecteur
        self.installation = installation
        self.avis = avis
        self.apres = apres
    }

    func annuler(_ bail: Int) async {
        let annulee = await avis.agir(avec: service, reussite: TextesAcces.sortieAnnulee) {
            try await $0.annulerSortie(bail: bail, vuPar: lecteur, dans: installation)
        }
        if annulee { await apres() }
    }
}

struct BoutonAnnulerSortie: View {
    let bail: Bail
    let annulation: AnnulationDeSortie
    /// Un second toucher partirait en refus (409) par-dessus la réussite.
    @State private var envoi = false

    var body: some View {
        Button {
            envoi = true
            Task {
                await annulation.annuler(bail.id)
                envoi = false
            }
        } label: {
            LibelleDeGeste(titre: TextesAcces.annulerSortie)
        }
        .disabled(envoi)
        .gesteEnLigne()
        .accessibilityIdentifier("bail.annulerSortie.\(bail.id)")
    }
}
