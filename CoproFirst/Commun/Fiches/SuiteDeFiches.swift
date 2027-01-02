// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Ce qu'une fiche du conseil ouvre : une autre fiche, ou un dossier.
enum EtapeDeFiche: Hashable {
    case fiche(FicheAOuvrir)
    case dossier(Int)
}

/// La fiche choisie dans la liste, et celles qu'elle ouvre à son tour (#746).
///
/// Sur iPhone, un lien POUSSE la suivante (`LienDansLaFiche`). Dans la colonne de fiche de l'iPad, un lien
/// poussé partait dans la pile de la PAGE — des piles sœurs partagent la barre de leur colonne
/// (`ColonneDeFiche`) — : le lot prenait toute la largeur et la liste disparaissait. Là, la suivante
/// REMPLACE la fiche dans sa colonne, « Retour » en tête ramène à la précédente, la liste reste.
struct SuiteDeFiches: View {
    let depart: FicheAOuvrir
    let source: SourceDesFiches
    @State private var suivies: [EtapeDeFiche] = []
    @Environment(\.dansLaColonneDeFiche) private var dansLaColonne
    @Environment(\.palette) private var palette

    var body: some View {
        if dansLaColonne {
            VStack(alignment: .leading, spacing: 0) {
                if !suivies.isEmpty {
                    Button(action: revenir) {
                        Label(TextesFiches.retour, systemImage: "chevron.backward")
                            .font(.body.weight(.medium))
                            .frame(minHeight: Mise.cible)
                            .contentShape(.rect)
                    }
                    .tint(palette.primary)
                    .padding(.horizontal, Mise.marge)
                    // Sur le bouton, déjà UN élément : `elementIdentifie` lui ôtait son rôle et son action.
                    .accessibilityIdentifier("fiche.retour")
                }
                EcranDEtape(etape: suivies.last ?? .fiche(depart), source: source)
                    .id(suivies.count)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .fondDePage()
            .environment(\.ouvrirDansLaColonne, { suivies.append($0) })
            .accessibilityAction(.escape, revenir)
        } else {
            EcranDEtape(etape: .fiche(depart), source: source)
        }
    }

    private func revenir() { _ = suivies.popLast() }
}

/// Une carte ou une ligne d'une fiche qui en ouvre une autre : poussée dans la pile, ou à sa place dans la
/// colonne de fiche (`SuiteDeFiches`).
struct LienDansLaFiche<Etiquette: View>: View {
    let etape: EtapeDeFiche
    let source: SourceDesFiches
    @ViewBuilder let etiquette: () -> Etiquette
    @Environment(\.ouvrirDansLaColonne) private var ouvrir
    @Environment(\.gardeHorsLigne) private var garder

    var body: some View {
        if let ouvrir {
            Button { ouvrir(etape) } label: { etiquette() }
        } else {
            NavigationLink {
                EcranDEtape(etape: etape, source: source).environment(\.gardeHorsLigne, garder)
            } label: {
                etiquette()
            }
        }
    }
}

private struct EcranDEtape: View {
    let etape: EtapeDeFiche
    let source: SourceDesFiches

    var body: some View {
        switch etape {
        case .fiche(let cible): FicheDuConseilView(cible: cible, source: source)
        case .dossier(let id): DetailAffaireView(id: id, installation: source.installation)
        }
    }
}

private struct CleOuvrirDansLaColonne: EnvironmentKey {
    static var defaultValue: (@MainActor (EtapeDeFiche) -> Void)? { nil }
}

extension EnvironmentValues {
    /// Posé dans la colonne de fiche seulement : ce qu'un lien ouvre y remplace la fiche.
    fileprivate var ouvrirDansLaColonne: (@MainActor (EtapeDeFiche) -> Void)? {
        get { self[CleOuvrirDansLaColonne.self] }
        set { self[CleOuvrirDansLaColonne.self] = newValue }
    }
}
