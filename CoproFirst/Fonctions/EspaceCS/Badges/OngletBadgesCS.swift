// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import QuickLook
import SwiftUI

/// « Badges & télécommandes » (onglet `badges`, `BadgesCopropriete.svelte`) : qui
/// détient quoi. La recherche en tête (code, porteur, lot), le type dessous, puis une ligne
/// par porteur, qui se déplie (#929) — la question qu'on pose à cette liste est « que détient
/// cette personne ».
///
/// Le conseil y tient le parc à jour (#943) : enregistrer un accès, le corriger, exporter un type ; l'administration
/// retire en plus une ligne saisie par erreur. Après chaque geste, tout le parc se relit : un badge remis change de
/// porteur, et les écarts avec lui.
///
/// 🔒 Les noms et les lots ne quittent l'écran que par l'export, demandé : ni lecture gardée hors ligne, ni widget,
/// ni montre.
struct OngletBadgesCS: OngletDePage {
    let contexte: ContexteOnglet
    @State private var parc: [AccesDuParc]?
    @State private var erreur: String?
    @State private var pli = PliDuParc()
    @State private var feuille: FeuilleDuParc?
    @State private var aSupprimer: AccesDuParc?
    @State private var classeur: URL?
    @State private var exportEnCours = false
    /// Les relectures qui suivent un geste : les écarts se relisent avec le parc.
    @State private var gestes = 0
    @Environment(\.palette) private var palette
    @Environment(\.defilementDePage) private var defilement
    @Environment(\.accessibilityReduceMotion) private var mouvementReduit

    init(contexte: ContexteOnglet) { self.contexte = contexte }

    var body: some View {
        if let service = contexte.serviceBadges {
            contenu(service)
                .task(id: contexte.actualisation) { await charger(service) }
                .sheet(item: $feuille, onDismiss: { contexte.avis.feuilleFermee() }, content: { feuille in
                    FeuilleAccesDuParc(
                        feuille: feuille, installation: contexte.installation, service: contexte.service,
                        parc: service, avis: contexte.avis
                    ) { porteur in Task { await relire(service, puisMontrer: porteur) } }
                })
                // Sur la liste, jamais sur une rangée : elle n'entrerait pas dans l'arbre d'accessibilité.
                .alert(
                    aSupprimer.map(TextesSaisieAcces.supprimerTitre) ?? "", isPresented: suppressionPosee,
                    presenting: aSupprimer
                ) { acces in
                    Button(TextesSaisieAcces.supprimer, role: .destructive) {
                        Task { await supprimer(acces, service) }
                    }
                    .accessibilityIdentifier("cs.acces.supprimer.confirmer")
                    Button(TextesFeuille.annuler, role: .cancel) {}
                } message: { _ in
                    Text(TextesSaisieAcces.supprimerMessage)
                }
                .quickLookPreview($classeur)
                .sensoryFeedback(.success, trigger: gestes)
        } else {
            MessageErreur(texte: TextesOnglets.serviceAbsent)
        }
    }

    @ViewBuilder
    private func contenu(_ service: any ServiceBadgesCS) -> some View {
        if let parc {
            VStack(alignment: .leading, spacing: 16) {
                actions(service)
                if let erreur { MessageErreur(texte: erreur) { Task { await charger(service) } } }
                EcartsDuParc(
                    service: service, installation: contexte.installation,
                    actualisation: contexte.actualisation + gestes)
                liste(parc)
            }
        } else if let erreur {
            VStack(alignment: .leading, spacing: 8) {
                Text(TextesBadgesCS.erreurTitre).font(.headline).foregroundStyle(palette.text)
                MessageErreur(texte: erreur) { Task { await charger(service) } }
            }
        } else {
            VStack(spacing: 12) {
                ForEach(0..<3, id: \.self) { rang in
                    CarteDePorteur(
                        groupe: GroupeDuParc.par([TextesBadgesCS.exempleSquelette])[0],
                        pli: Pliage(
                            ouvert: false, precision: TextesBadgesCS.acces(1),
                            identifiant: "cs.badges.squelette.\(rang)") {})
                }
            }
            .redacted(reason: .placeholder)
            .accessibilityLabel("Chargement")
        }
    }

    private var suppressionPosee: Binding<Bool> {
        Binding(get: { aSupprimer != nil }, set: { if !$0 { aSupprimer = nil } })
    }

    /// Enregistrer, puis un export par type — offerts aussi sur un parc vide : le premier accès s'y enregistre.
    private func actions(_ service: any ServiceBadgesCS) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                feuille = .nouvel
            } label: {
                Label(TextesSaisieAcces.enregistrerUn, systemImage: "plus").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(palette.primaryPlein)
            .controlSize(.large)
            .gesteEnLigne()
            .elementIdentifie("cs.acces.ajouter", lu: TextesSaisieAcces.enregistrerUn)
            RangeeDeGestes {
                ForEach(TypeAcces.allCases) { type in
                    Button(TextesSaisieAcces.exporter(type)) { Task { await exporter(type, service) } }
                        .buttonStyle(.bordered)
                        .tint(palette.primary)
                        .disabled(exportEnCours)
                        .gesteEnLigne()
                        .accessibilityIdentifier("cs.acces.exporter.\(type.rawValue)")
                }
            }
        }
    }

    @ViewBuilder
    private func liste(_ parc: [AccesDuParc]) -> some View {
        if parc.isEmpty {
            ContentUnavailableView(
                TextesBadgesCS.videTitre, systemImage: "key.slash", description: Text(TextesBadgesCS.videMessage))
        } else {
            let groupes = pli.groupes(parc)
            let ouvert = pli.ouvert(groupes)
            VStack(alignment: .leading, spacing: 12) {
                ChampRecherche(
                    texte: $pli.recherche, indication: TextesBadgesCS.recherche, identifiant: "cs.badges.recherche")
                FiltreTypes(type: $pli.type)
                if groupes.isEmpty {
                    Text(TextesBadgesCS.aucunResultat).font(.subheadline).foregroundStyle(palette.textMuted)
                }
                LazyVStack(spacing: 10) {
                    ForEach(groupes) { carte($0, ouverte: ouvert == $0.cle, parmi: groupes) }
                }
                Text(TextesBadgesCS.compte(groupes.reduce(0) { $0 + $1.acces.count }, sur: parc.count))
                    .font(.footnote)
                    .foregroundStyle(palette.textMuted)
                    .accessibilityIdentifier("cs.badges.compte")
            }
            .animation(.snappy(duration: 0.2), value: groupes)
        }
    }

    private func carte(_ groupe: GroupeDuParc, ouverte: Bool, parmi groupes: [GroupeDuParc]) -> some View {
        let identifiant = "cs.badges.porteur.\(groupe.acces[0].id)"
        return CarteDePorteur(
            groupe: groupe,
            pli: Pliage(
                ouvert: ouverte, precision: TextesBadgesCS.acces(groupe.acces.count), identifiant: identifiant
            ) {
                Pliage.basculer(versLe: ouverte ? nil : identifiant, dans: defilement, anime: !mouvementReduit) {
                    pli.basculer(groupe, parmi: groupes)
                }
            },
            gestes: GestesDUnAcces(
                corriger: { feuille = .correction($0) },
                supprimer: contexte.droits.administrateur ? { aSupprimer = $0 } : nil))
    }

    private func charger(_ service: any ServiceBadgesCS) async {
        do {
            parc = try await service.parc(contexte.installation)
            erreur = nil
        } catch {
            if parc == nil { erreur = ErreurService.phrase(error, sinon: TextesBadgesCS.erreurTitre) }
        }
    }

    /// Après un geste, la liste d'avant ne vaut plus : un échec de relecture se dit au-dessus d'elle.
    private func relire(_ service: any ServiceBadgesCS, puisMontrer porteur: String? = nil) async {
        gestes += 1
        do {
            let lu = try await service.parc(contexte.installation)
            withAnimation(mouvementReduit ? nil : .snappy) {
                (parc, erreur) = (lu, nil)
                if let porteur { pli.montrer(porteur, dans: lu) }
            }
            guard let porteur else { return }
            // Le temps que la feuille se ferme et que la liste relue se pose.
            do { try await Task.sleep(for: .milliseconds(350)) } catch { return }
            withAnimation(mouvementReduit ? nil : .snappy) {
                // La clé de sa RANGÉE, pas l'ancre de son en-tête : sous le bord, la liste ne l'a pas encore créé.
                defilement?.scrollTo(porteur, anchor: .top)
            }
        } catch {
            erreur = ErreurService.phrase(error, sinon: TextesBadgesCS.erreurTitre)
        }
    }

    private func supprimer(_ acces: AccesDuParc, _ service: any ServiceBadgesCS) async {
        let installation = contexte.installation
        let fait = await contexte.avis.agir(avec: service, reussite: TextesSaisieAcces.supprime) {
            try await $0.supprimer(acces, dans: installation)
        }
        if fait { await relire(service) }
    }

    private func exporter(_ type: TypeAcces, _ service: any ServiceBadgesCS) async {
        exportEnCours = true
        defer { exportEnCours = false }
        do {
            classeur = try await service.classeur(type, dans: contexte.installation)
        } catch {
            contexte.avis.dire(ErreurService.depuis(error).phrase, ton: .error)
        }
    }
}

/// Le filtre « Type » : Tous, puis les familles du site (`TYPES_ACCES`, généré).
private struct FiltreTypes: View {
    @Binding var type: TypeAcces?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(TextesBadgesCS.type).styleLibelle()
            RangeeDePastilles(retenue: type, debord: Mise.marge) {
                HStack(spacing: 8) {
                    Pastille(libelle: TextesBadgesCS.tous, retenue: type == nil) { type = nil }
                        .repereDePastille(nil as TypeAcces?)
                    ForEach(TypeAcces.allCases) { option in
                        Pastille(libelle: option.libelle, retenue: type == option) {
                            withAnimation(.snappy(duration: 0.2)) { type = type == option ? nil : option }
                        }
                        .accessibilityIdentifier("cs.badges.type.\(option.rawValue)")
                        .repereDePastille(option as TypeAcces?)
                    }
                }
                .padding(.vertical, 2)
            }
            .sensoryFeedback(.selection, trigger: type)
        }
    }
}
