// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Les deux gestes d'accès (`FormulairesAcces.svelte`), chacun dans sa feuille :
/// « Nouvel accès » DEMANDE au syndic ce qu'on n'a pas, « Déclarer » SIGNALE ce
/// qu'on détient déjà.
enum FeuilleAcces: Identifiable {
    case demander, declarer
    /// Les badges d'un bail du bailleur (#770).
    case acces(Bail)

    /// Les badges et leur historique tiennent mal dans une mi-hauteur.
    var pleine: Bool {
        if case .acces = self { true } else { false }
    }

    var id: String {
        switch self {
        case .demander: "demander"
        case .declarer: "declarer"
        case .acces(let bail): "acces-\(bail.id)"
        }
    }
}

/// « Nouvelle demande d'accès » : type, un de SES lots, quantité, motif et commentaire ; ce que la demande
/// coûtera se lit avant l'envoi (#908).
struct DemanderAccesView: View {
    let lots: [LotDuCompte]
    let installation: Installation
    let service: any ServiceAcces
    let fait: (String) -> Void
    @State private var demande = DemandeAcces()
    @State private var envoi = false
    @State private var erreur: String?
    @Environment(\.dismiss) private var fermer
    @Environment(\.palette) private var palette

    /// Comme le site : sans lot ni motif, rien ne part.
    private var complete: Bool { demande.lotId != nil && demande.raison != nil }

    var body: some View {
        FeuilleDeSaisie(titre: TextesAcces.nouvelleDemande, erreur: erreur) {
            Section(TextesAcces.typeDAcces) {
                Picker(TextesAcces.typeDAcces, selection: $demande.type) {
                    ForEach(TypeAcces.allCases) { Text($0.libelle).tag($0) }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            }
            Section {
                Picker(TextesAcces.lotConcerne, selection: $demande.lotId) {
                    Text(TextesAcces.selectionner).tag(Int?.none)
                    // Seuls SES lots : `/lots/mes-lots` ne sert jamais celui d'un voisin.
                    ForEach(lots) { Text($0.intitule).tag(Int?.some($0.id)) }
                }
                .accessibilityIdentifier("acces.demande.lot")
                Stepper(value: $demande.quantite, in: 1...5) {
                    LabeledContent(TextesAcces.quantite, value: FormatsDuSite.nombre(demande.quantite))
                }
            } footer: {
                FacturationDeLaDemande(demande: demande, service: service)
            }
            MotifEtCommentaire(demande: $demande)
        } barre: {
            BoutonsFeuille(
                envoi: envoi, actif: complete, identifiant: "acces.feuille.enregistrer", envoyer: envoyer)
        }
        .disabled(envoi)
        .onAppear { if lots.count == 1 { demande.lotId = lots[0].id } }
    }

    private func envoyer() async {
        envoi = true
        defer { envoi = false }
        do {
            try await service.demander(demande, dans: installation)
            fait(TextesAcces.demandeEnvoyee)
            fermer()
        } catch {
            withAnimation(.snappy) { erreur = ErreurService.depuis(error).phrase }
        }
    }
}

/// « Déclarer un accès existant » : type (télécommande par défaut) et code.
struct DeclarerAccesView: View {
    let installation: Installation
    let service: any ServiceAcces
    let fait: (String) -> Void
    @State private var type = TypeAcces.telecommande
    @State private var code = ""
    @State private var envoi = false
    @State private var erreur: String?
    @FocusState private var champ: Bool
    @Environment(\.dismiss) private var fermer
    @Environment(\.palette) private var palette

    var body: some View {
        FeuilleDeSaisie(titre: TextesAcces.declarerExistant, erreur: erreur) {
            Section(TextesAcces.typeDAcces) {
                Picker(TextesAcces.typeDAcces, selection: $type) {
                    ForEach(TypeAcces.allCases) { Text($0.libelle).tag($0) }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            }
            Section {
                TextField(TextesAcces.codeIndication, text: $code)
                    .font(.body.monospaced())
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .focused($champ)
                    .submitLabel(.done)
                    .onSubmit { Task { await envoyer() } }
                    .accessibilityIdentifier("acces.declarer.code")
            } header: {
                Text(TextesAcces.codeReference)
            } footer: {
                Text(TextesAcces.codeAide)
            }
        } barre: {
            BoutonsFeuille(envoi: envoi, identifiant: "acces.feuille.enregistrer", envoyer: envoyer)
        }
        .disabled(envoi)
        .onAppear { champ = true }
    }

    private func envoyer() async {
        let saisi = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !saisi.isEmpty else {
            erreur = TextesAcces.saisirUnCode
            return
        }
        // Effacée d'abord : le clavier envoie aussi, hors de la barre (`FeuilleDeSaisie`, #903).
        (envoi, erreur) = (true, nil)
        defer { envoi = false }
        do {
            let importResolu = try await service.declarer(type, code: saisi, dans: installation)
            fait(importResolu ? TextesAcces.accesEnregistreImport : TextesAcces.accesEnregistre)
            fermer()
        } catch {
            withAnimation(.snappy) { erreur = ErreurService.depuis(error).phrase }
        }
    }
}
