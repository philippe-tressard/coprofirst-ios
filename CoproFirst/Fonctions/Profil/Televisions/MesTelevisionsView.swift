// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Profil › Mes TV (#443) — `MesTelevisions.svelte` du site : « Appairer une TV » avec le code
/// qu'elle affiche et un nom, la liste des TV du compte (dernière lecture, date d'appairage), le
/// retrait confirmé en rouge. Ouvert à TOUT profil ; derrière `sert(.plancher)` (Profil).
///
/// La forme est celle de toute liste du Profil : `Chargement` (jamais un « aucune » qui prendrait
/// un échec pour une absence), l'action primaire en tête, la création en feuille.
struct MesTelevisionsView: View {
    let installation: Installation
    @Environment(Parcours.self) private var parcours
    @Environment(\.palette) private var palette
    @State private var feuille = false
    @State private var aRetirer: TelevisionDuCompte?
    @State private var erreur: ErreurService?
    @State private var avis = AvisDuGeste()
    /// Augmente à chaque appairage confirmé : la liste se relit quand la TV a eu le temps de
    /// venir chercher son accès.
    @State private var appairages = 0
    @State private var retraits = 0

    var body: some View {
        let service = parcours.service.serviceTelevisions
        Chargement {
            guard let service else { throw ErreurService.inattendue(501) }
            return try await service.televisions(dans: installation)
        } contenu: { televisions, recharger in
            liste(televisions)
                .task(id: appairages) {
                    guard appairages > 0 else { return }
                    try? await Task.sleep(for: TextesTelevisions.relectureApresAppairage)
                    if !Task.isCancelled { recharger() }
                }
                .confirmationDialog(
                    TextesTelevisions.retirerTitre,
                    isPresented: Binding(get: { aRetirer != nil }, set: { if !$0 { aRetirer = nil } }),
                    titleVisibility: .visible, presenting: aRetirer
                ) { tv in
                    Button(TextesTelevisions.retirer, role: .destructive) {
                        Task { await retirer(tv, recharger) }
                    }
                    .accessibilityIdentifier("televisions.retirer.confirmer")
                } message: { tv in
                    Text(TextesTelevisions.retirerMessage(tv))
                }
        } squelette: {
            liste([TelevisionDuCompte(id: 0, nom: Langue.texte("Salon"), creeLe: .now, vuLe: .now, expireLe: .now)])
        }
        .background(palette.bg)
        .navigationTitle(TextesTelevisions.titre)
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .top, spacing: 0) { BandeauHorsLigne() }
        .avisEphemere(avis)
        .sensoryFeedback(.success, trigger: retraits)
        .sheet(
            isPresented: $feuille, onDismiss: { avis.feuilleFermee() },
            content: {
                if let service {
                    FeuilleTelevision(service: service, installation: installation) { nom in
                        avis.direApresFermeture(TextesTelevisions.appairee(nom))
                        appairages += 1
                    }
                    .presentationDetents([.large])
                    .presentationDragIndicator(.visible)
                }
            })
    }

    private func liste(_ televisions: [TelevisionDuCompte]) -> some View {
        List {
            Section {
                Button {
                    feuille = true
                } label: {
                    Label(TextesTelevisions.appairer, systemImage: "plus")
                }
                .buttonStyle(.plein)
                .gesteEnLigne()
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
                .accessibilityIdentifier("televisions.appairer")
            } footer: {
                Text(TextesTelevisions.aide).foregroundStyle(palette.textMuted)
            }
            if let erreur {
                MessageErreur(texte: erreur.phrase)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
            }
            Section {
                if televisions.isEmpty {
                    // Dans la liste, sous l'action : jamais par-dessus le bouton, au très grand texte.
                    Text(TextesTelevisions.vide)
                        .foregroundStyle(palette.textMuted)
                        .listRowBackground(palette.surface)
                        .accessibilityIdentifier("televisions.vide")
                }
                ForEach(televisions) { ligne($0) }
            }
        }
        .scrollContentBackground(.hidden)
        .largeurDeLecture()
        .animation(.snappy, value: televisions)
    }

    /// Le nom, sa dernière lecture et sa date d'appairage, puis « Retirer » — en colonne au très
    /// grand texte.
    private func ligne(_ tv: TelevisionDuCompte) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) { identite(tv); Spacer(minLength: 8); bouton(tv) }
            VStack(alignment: .leading, spacing: 8) { identite(tv); bouton(tv) }
        }
        .padding(.vertical, 4)
        .listRowBackground(palette.surface)
        // Un conteneur : l'identifiant de la rangée ne recouvre pas celui de son bouton.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("television.\(tv.id)")
    }

    private func identite(_ tv: TelevisionDuCompte) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Label(tv.nom, systemImage: TextesTelevisions.symbole)
                .font(.body.weight(.semibold))
                .foregroundStyle(palette.text)
            Text(TextesTelevisions.lecture(tv)).font(.footnote).foregroundStyle(palette.textMuted)
        }
        .accessibilityElement(children: .combine)
    }

    private func bouton(_ tv: TelevisionDuCompte) -> some View {
        Button(TextesTelevisions.retirer, role: .destructive) { aRetirer = tv }
            .buttonStyle(.bordered)
            .tint(palette.danger)
            .frame(minHeight: Mise.cible)
            .gesteEnLigne()
            .accessibilityLabel(TextesTelevisions.retirerLibelle(tv))
            .accessibilityIdentifier("television.\(tv.id).retirer")
    }

    private func retirer(_ tv: TelevisionDuCompte, _ recharger: () -> Void) async {
        aRetirer = nil
        erreur = nil
        do {
            guard let service = parcours.service.serviceTelevisions else { throw ErreurService.inattendue(501) }
            try await service.retirerTelevision(tv.id, dans: installation)
            avis.dire(TextesTelevisions.retiree)
            retraits += 1
            recharger()
        } catch {
            withAnimation(.snappy) { self.erreur = ErreurService.depuis(error) }
        }
    }
}

/// « Appairer une TV » (`FormulaireCreation` de `MesTelevisions.svelte`) : le code que la TV
/// affiche et son nom, puis la mise en garde du site. « Enregistrer » reste grisé tant que le
/// site refuserait ; un code inconnu rend la phrase du serveur.
struct FeuilleTelevision: View {
    let service: any ServiceTelevisions
    let installation: Installation
    let appairee: (String) -> Void
    @State private var saisie = SaisieTelevision()
    @State private var envoi = false
    @State private var erreur: String?
    @Environment(\.dismiss) private var fermer

    var body: some View {
        FeuilleDeSaisie(titre: TextesTelevisions.appairer, erreur: erreur) {
            Section {
                TextField(TextesTelevisions.codeExemple, text: $saisie.code)
                    .font(.body.monospaced())
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .textContentType(.oneTimeCode)
                    .accessibilityLabel(TextesTelevisions.code)
                    .accessibilityIdentifier("televisions.feuille.code")
            } header: {
                Text(TextesTelevisions.code)
            } footer: {
                Text(TextesTelevisions.aideCode)
            }
            Section {
                TextField(TextesTelevisions.nomExemple, text: $saisie.nom)
                    .onChange(of: saisie.nom) { _, nom in
                        let plafond = SaisieTelevision.nomMax
                        if nom.count > plafond { saisie.nom = String(nom.prefix(plafond)) }
                    }
                    .accessibilityLabel(TextesTelevisions.nom)
                    .accessibilityIdentifier("televisions.feuille.nom")
            } header: {
                Text(TextesTelevisions.nom)
            } footer: {
                Text(TextesTelevisions.miseEnGarde)
            }
        } barre: {
            BoutonsFeuille(envoi: envoi, actif: saisie.complete, identifiant: "televisions.feuille.enregistrer") {
                await envoyer()
            }
        }
        .disabled(envoi)
        .animation(.snappy, value: erreur)
    }

    private func envoyer() async {
        envoi = true
        defer { envoi = false }
        do {
            let nom = try await service.appairerTelevision(saisie, dans: installation)
            appairee(nom)
            fermer()
        } catch {
            withAnimation(.snappy) { erreur = ErreurService.depuis(error).phrase }
        }
    }
}
