// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Les écarts du parc à la règle de la copropriété (`ConstatsBadges.svelte`) : un encart par
/// type d'accès, au-dessus de la liste — les badges et leurs lots, les télécommandes et leurs
/// accès fixes (#3702). Deux lectures, deux encarts : l'échec de l'une ne tait pas l'autre.
///
/// Jamais bloquant : un écart se règle en corrigeant l'accès, sur le site. Et rien ne s'affiche
/// tant que la lecture n'a pas abouti — un constat qu'on n'a pas pu lire ne se présente pas
/// comme « aucun écart » ; aucun écart, aucun encart. Chaque encart est REPLIÉ à l'ouverture,
/// son titre et son compte seuls : une résidence aux dizaines d'écarts repoussait la liste hors
/// de l'écran d'un téléphone (parité avec l'app Android, coprofirst-android#607).
struct EcartsDuParc: View {
    let service: any ServiceBadgesCS
    let installation: Installation
    let actualisation: Int
    @State private var lus: [TypeAcces: [ConstatDuLot]] = [:]
    @State private var deplies: Set<TypeAcces> = []
    @Environment(\.palette) private var palette

    /// Les types dont l'installation sert les écarts : les badges au plancher, les
    /// télécommandes depuis le contrat 3.14.0 (`VersionContrat.constatsTelecommandes`).
    nonisolated static func types(servis installation: Installation) -> [TypeAcces] {
        TypeAcces.allCases.filter { $0 == .vigik || installation.sert(.constatsTelecommandes) }
    }

    var body: some View {
        let types = Self.types(servis: installation)
        VStack(alignment: .leading, spacing: 12) {
            ForEach(types) { type in
                if let ecarts = lus[type], !ecarts.isEmpty {
                    Carte {
                        VStack(alignment: .leading, spacing: 10) {
                            EnTeteDepliable(
                                titre: TextesBadgesCS.ecarts(type), deplie: deplie(type),
                                deplier: TextesBadgesCS.deplierEcarts, replier: TextesBadgesCS.replierEcarts)
                            .accessibilityIdentifier("cs.badges.ecarts.\(type.rawValue).entete")
                            Text(TextesBadgesCS.constats(ecarts.count))
                                .font(.subheadline).foregroundStyle(palette.textMuted)
                            if deplies.contains(type) {
                                ConstatsDuLot(constats: ecarts, avecLots: true).transition(.opacity)
                            }
                        }
                    }
                    // Un conteneur : son identifiant ne recouvre pas celui de l'en-tête.
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("cs.badges.ecarts.\(type.rawValue)")
                }
            }
        }
        .animation(.snappy(duration: 0.2), value: lus)
        .animation(.snappy(duration: 0.25), value: deplies)
        .task(id: actualisation) { await lire(types) }
    }

    private func deplie(_ type: TypeAcces) -> Binding<Bool> {
        Binding(
            get: { deplies.contains(type) },
            set: { ouvert in if ouvert { deplies.insert(type) } else { deplies.remove(type) } })
    }

    /// Chaque type à part : un échec tait son encart, et lui seul.
    private func lire(_ types: [TypeAcces]) async {
        let (service, installation) = (service, installation)
        await withTaskGroup(of: (TypeAcces, [ConstatDuLot]?).self) { groupe in
            for type in types {
                groupe.addTask { (type, try? await service.ecarts(type, installation)) }
            }
            for await (type, ecarts) in groupe { lus[type] = ecarts }
        }
    }
}
