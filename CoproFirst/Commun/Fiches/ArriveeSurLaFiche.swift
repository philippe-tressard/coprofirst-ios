// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// « Arrivée ou achat », sur la fiche d'une personne (`SectionArrivee.svelte`, coprofirst#4130, #837) : ce
/// qu'elle a déclaré, et ce que le conseil en fait, bien par bien — préparer le bail d'un locataire, ses réponses
/// déjà reprises, ou noter le bien comme traité. L'app n'enregistre pas de vente : elle dit où le faire.
struct ArriveeSurLaFiche: View {
    let compte: CompteDeFiche
    let source: SourceDesFiches
    let avis: AvisDuGeste
    /// Relire la fiche : des lots rattachés y paraissent.
    let relire: () -> Void
    @State private var arrivee: ArriveeDuCompte
    @Environment(\.palette) private var palette

    init(
        compte: CompteDeFiche, source: SourceDesFiches, avis: AvisDuGeste, relire: @escaping () -> Void,
        arrivee: ArriveeDuCompte
    ) {
        self.compte = compte
        self.source = source
        self.avis = avis
        self.relire = relire
        _arrivee = State(initialValue: arrivee)
    }

    var body: some View {
        SectionDeFiche(titre: TextesArrivee.titreFiche) {
            Carte {
                VStack(alignment: .leading, spacing: 8) {
                    ReponsesDuCompte(arrivee: arrivee, modifiable: compte.actif) {
                        avis.dire(TextesArrivee.enregistrees)
                    }
                }
            }
            .task { await arrivee.lire() }
            if let lue = arrivee.lue {
                ForEach(lue.biensARegler) { bien in carte(bien, lue) }
                if lue.aReglerSansBien {
                    Carte {
                        VStack(alignment: .leading, spacing: 8) {
                            if arrivee.questions.locataire, compte.actif { preparer(nil, lue) }
                            boutonTraite(nil)
                        }
                    }
                }
                if compte.actif, !lue.lotsDeSociete.isEmpty { societe }
            }
        }
    }

    private func carte(_ bien: BienDeclare, _ lue: ArriveeDeclaree) -> some View {
        Carte {
            VStack(alignment: .leading, spacing: 8) {
                Text(bien.nom).font(.headline).foregroundStyle(palette.text)
                if !compte.actif {
                    VideDeFiche(texte: TextesArrivee.rienAEnregistrer)
                } else if arrivee.questions.locataire {
                    if bien.lots.isEmpty { preparer(nil, lue) }
                    ForEach(bien.lots) { lot in preparer(lot, lue) }
                } else {
                    if bien.lots.isEmpty { VideDeFiche(texte: TextesArrivee.lotARetrouver) }
                    ForEach(bien.lots) { lot in VideDeFiche(texte: TextesArrivee.venteSurLeSite(lot.nom)) }
                }
                boutonTraite(bien.id)
            }
        }
    }

    @ViewBuilder private func preparer(_ lot: BienDeclare.LotSuggere?, _ lue: ArriveeDeclaree) -> some View {
        if let versLeBail = source.versLeBail {
            Button(lot.map { TextesArrivee.preparerLeBail($0.nom) } ?? TextesArrivee.preparerLeBail) {
                versLeBail(
                    BailAPreparer(
                        locataire: .init(id: compte.id, nom: compte.nomAffiche), lot: lot?.id, entree: lue.date))
            }
            .buttonStyle(.plein)
            .gesteEnLigne()
            .accessibilityIdentifier("arrivee.bail.\(lot?.id ?? 0)")
        }
    }

    private func boutonTraite(_ bien: Int?) -> some View {
        Button(TextesArrivee.traite) {
            Task { await avis.agir(avec: arrivee, reussite: TextesArrivee.noteTraite) { try await $0.traiter(bien) } }
        }
        .buttonStyle(.contour)
        .disabled(arrivee.enCours)
        .gesteEnLigne()
        .accessibilityIdentifier("arrivee.traite.\(bien ?? 0)")
    }

    private var societe: some View {
        Carte {
            VStack(alignment: .leading, spacing: 8) {
                Text(TextesArrivee.lotsDeSociete).font(.headline).foregroundStyle(palette.text)
                VideDeFiche(texte: TextesArrivee.lotsDeSocieteAide)
                LotsDeLaSociete(arrivee: arrivee)
                Button(TextesArrivee.rattacher) {
                    Task {
                        await avis.agir(avec: arrivee, reussite: TextesArrivee.rattaches, apres: relire) {
                            try await $0.rattacher()
                        }
                    }
                }
                .buttonStyle(.plein)
                .disabled(arrivee.enCours || arrivee.retenus.isEmpty)
                .gesteEnLigne()
                .accessibilityIdentifier("arrivee.rattacher")
            }
        }
    }
}
