// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Le motif et le commentaire d'une demande : le motif se choisit parmi trois, sans présélection, et le
/// commentaire reste facultatif (`ChampsDemandeAcces.svelte`).
struct MotifEtCommentaire: View {
    @Binding var demande: DemandeAcces

    var body: some View {
        Section(TextesAcces.motif) {
            FlowCapsules {
                ForEach(RaisonDemande.allCases, id: \.rawValue) { raison in
                    Pastille(libelle: raison.libelle, retenue: demande.raison == raison) { demande.raison = raison }
                        .accessibilityIdentifier("acces.demande.raison.\(raison.rawValue)")
                }
            }
            .sensoryFeedback(.selection, trigger: demande.raison)
        }
        Section {
            TextField(TextesDemandesDeBadge.commentaireIndication, text: $demande.motif, axis: .vertical)
                .lineLimit(2...6)
                .accessibilityIdentifier("acces.demande.commentaire")
        } header: {
            Text(TextesDemandesDeBadge.commentaire)
        } footer: {
            Text(TextesDemandesDeBadge.commentaireLecture)
        }
    }
}

/// Ce que la demande coûtera, et à qui, sous le lot et la quantité qui le décident : un aperçu SERVI (`ApercuServi` :
/// délai, réponse périmée ignorée, rien hors ligne, fondu), demandé pour le lot choisi et gardé par lot. Sa ligne
/// est réservée avant la réponse, invisible, comme le lieu d'une saisie. Une seule différence avec les autres
/// aperçus, celle du site : les conditions d'un AUTRE lot ne restent pas à l'écran pendant l'attente — on peut être
/// locataire de l'un et propriétaire de l'autre, et la ligne dirait à tort qui paie. Sans prix réglé pour un
/// propriétaire, rien : elle n'annonce pas « gratuit ».
struct FacturationDeLaDemande: View {
    let demande: DemandeAcces
    let service: any ServiceDemandesDeBadge
    @Environment(\.palette) private var palette

    var body: some View {
        if let lot = demande.lotId {
            ApercuServi(
                lot,
                demander: { [service] _, installation, lot in
                    ConditionsDuLot(
                        lot: lot, conditions: try await service.conditionsDeDemande(lot: lot, dans: installation))
                },
                contenu: { (servies: ConditionsDuLot?) in
                    let conditions = servies?.lot == lot ? servies?.conditions : nil
                    ligne(conditions?.annonce(type: demande.type, quantite: demande.quantite))
                })
        }
    }

    private func ligne(_ annonce: AnnonceDeFacturation?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(annonce?.titre ?? FormatsDuSite.tiret).fontWeight(.semibold).foregroundStyle(palette.text)
            if let suite = annonce?.suite { Text(suite) }
        }
        .contentTransition(.opacity)
        .opacity(annonce == nil ? 0 : 1)
        .accessibilityElement(children: .combine)
        .accessibilityHidden(annonce == nil)
        .accessibilityIdentifier("acces.demande.facturation")
    }
}
