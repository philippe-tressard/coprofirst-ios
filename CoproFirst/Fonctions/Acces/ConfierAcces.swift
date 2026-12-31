// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// **Confier un accès du lot à une personne extérieure, ou corriger sa fiche** (#720,
/// coprofirst#3777) — `ConfierBadge.svelte` et `ChampsPersonneExterieure.svelte` : sa fonction
/// et son nom, requis ; un téléphone et un courriel, s'il le faut. Le site ouvre le formulaire
/// sous la ligne du badge ; l'app, dans une feuille (divergence déclarée, `ux-patterns-ios`).
///
/// Offert seulement si le serveur le dit (`AccesDetenu.confiable`) ; le serveur reste le seul
/// juge, et un refus s'affiche en tête de la feuille, avec sa phrase.
struct ConfierAccesView: View {
    let acces: AccesDetenu
    let installation: Installation
    let service: any ServiceAcces
    /// Après un geste réussi : la phrase à dire, la liste se relit.
    let fait: (String) -> Void
    @State private var saisie: SaisiePersonneExterieure
    @State private var envoi = false
    @State private var erreur: String?
    @Environment(\.dismiss) private var fermer

    init(
        acces: AccesDetenu, installation: Installation, service: any ServiceAcces, fait: @escaping (String) -> Void
    ) {
        self.acces = acces
        self.installation = installation
        self.service = service
        self.fait = fait
        _saisie = State(initialValue: SaisiePersonneExterieure(acces.ficheACorriger))
    }

    var body: some View {
        FeuilleDeSaisie(titre: TextesPersonneExterieure.titre, erreur: erreur) {
            Section {
                LabeledContent(LibellesAcces.typeAcces(acces.type)) {
                    Text(acces.code).font(.body.monospaced())
                }
            }
            ChampsPersonneExterieure(
                saisie: $saisie, identifiant: "acces.personne", aide: TextesPersonneExterieure.aide,
                focusAuDepart: acces.ficheACorriger == nil)
        } barre: {
            BoutonsFeuille(
                envoi: envoi, actif: !saisie.incomplete, identifiant: "acces.personne.enregistrer", envoyer: envoyer)
        }
        .disabled(envoi)
    }

    private func envoyer() async {
        guard !saisie.incomplete else { return }
        envoi = true
        defer { envoi = false }
        do {
            try await service.confier(acces, a: saisie, dans: installation)
            fait(TextesPersonneExterieure.confie)
            fermer()
        } catch {
            withAnimation(.snappy) { erreur = ErreurService.depuis(error).phrase }
        }
    }
}
