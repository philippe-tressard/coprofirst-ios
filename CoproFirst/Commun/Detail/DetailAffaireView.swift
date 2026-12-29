// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Le détail d'une affaire — et d'une actualité, qui en est une de catégorie
/// Actualité : en-tête, le fil de l'affaire (la demande, la suite, les comptes rendus, la
/// synthèse — `FilAffaire`), le fil des messages (pas sur
/// une actualité), et le bandeau de ses gestes (`BandeauAffaire`), selon ce que le
/// serveur ouvre au lecteur.
struct DetailAffaireView: View {
    let id: Int
    let installation: Installation
    @Environment(Parcours.self) private var parcours
    @Environment(\.palette) private var palette

    var body: some View {
        let service = parcours.service
        let installation = installation
        Chargement(
            charger: { [id] in try await service.affaire(id, dans: installation) },
            contenu: { affaire, recharger in
                ContenuAffaire(affaire: affaire, installation: installation, recharger: recharger)
                    .bandeauAffaire(affaire, installation: installation, recharger: recharger)
                    .gestesHistorique(affaire, installation: installation, recharger: recharger)
            },
            squelette: { ContenuAffaire(affaire: Self.squelette, installation: installation, recharger: {}) }
        )
        .background(palette.bg)
        .navigationBarTitleDisplayMode(.inline)
        // Hors ligne : d'où vient ce qu'on lit, et pourquoi le bandeau du bas est grisé (#101).
        .safeAreaInset(edge: .top, spacing: 0) { BandeauHorsLigne() }
        // Le bandeau occupe le bas : la barre d'onglets s'efface dès l'arrivée — squelette
        // compris, pour ne pas sauter — et revient au retour, comme Photos ou Fichiers.
        .toolbar(.hidden, for: .tabBar)
        .pageVue(CheminDuSite.affaire(id))
    }

    /// La forme d'une affaire, le temps qu'elle arrive.
    static let squelette = DetailAffaire(
        id: 0, numero: "A-0000",
        titre: "Un dossier de la résidence qui se charge",  // langue : squelette masqué (redacted), jamais lu
        description: String(
            repeating: "Le détail du dossier arrive. ", count: 5),  // langue : squelette masqué (redacted), jamais lu
        categorie: "", statut: "ouvert", urgente: false, creeLe: .now,
        auteur: "Le conseil syndical", lieu: "Bâtiment",  // langue : squelette masqué (redacted), jamais lu
        suites: [])
}

private struct ContenuAffaire: View {
    let affaire: DetailAffaire
    let installation: Installation
    let recharger: () -> Void
    @Environment(\.palette) private var palette

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                EnTeteAffaire(affaire: affaire)
                // La proposition de reclassement d'un dossier Bug, à son auteur (#717).
                if let proposition = affaire.reclassement {
                    EncartReclassement(
                        affaire: affaire.id, proposition: proposition, installation: installation, recharger: recharger)
                    .transition(.opacity)
                }
                // La demande, la suite, les comptes rendus, la synthèse : le fil (#178).
                FilAffaire(affaire: affaire, installation: installation)
                // Pas de messages sur une actualité : elle informe, on n'y répond pas.
                if !affaire.estActualite {
                    FilMessagesAffaire(affaire: affaire, installation: installation)
                }
            }
            .padding(Mise.marge)
            .largeurDeLecture()
        }
        .background(palette.bg)
        .navigationTitle(affaire.numero)
        .actualisable { recharger() }
    }
}

private struct EnTeteAffaire: View {
    let affaire: DetailAffaire
    @Environment(\.palette) private var palette
    /// À côté d'une liste, la fiche n'a pas de barre : son numéro passe dans l'en-tête.
    @Environment(\.dansLaColonneDeFiche) private var dansLaColonne

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(affaire.estActualite ? "Actualité" : "Dossier")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(affaire.estActualite ? palette.primary : palette.filRouge)
                if affaire.urgente {
                    Label("Urgent", systemImage: "exclamationmark.triangle.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(palette.danger)
                }
                if affaire.epingle {
                    Image(systemName: "pin.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(palette.primary)
                        .accessibilityLabel(OptionAffaire.toutes.first { $0.cle == "epingle" }?.etat ?? "")
                }
                if affaire.archivee {
                    Label("Archivé", systemImage: "archivebox")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(palette.textMuted)
                }
                if dansLaColonne {
                    Text(affaire.numero)
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(palette.textMuted)
                        .accessibilityIdentifier("affaire.numero")
                }
                Spacer(minLength: 0)
                if let etat = affaire.etat { PastilleStatut(etat) }
            }
            // Sur sa ligne : à côté de l'état, elle ne tiendrait pas sur un téléphone (#879).
            PastilleStandBy(reprise: affaire.standByReprise)
                .accessibilityIdentifier("affaire.standby")
            Text(affaire.titre)
                .font(.titre(.title))
                .foregroundStyle(palette.text)
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 4) {
                EtiquetteLieu(lieu: affaire.lieu)
                Label {
                    Text(FormatsDuSite.dateHeureLongue(affaire.creeLe))
                } icon: {
                    Image(systemName: "calendar")
                }
                if let auteur = affaire.auteur {
                    Label(auteur, systemImage: "person")
                }
                // Une ligne par prestataire, le rythme après le dernier (#181).
                if let intervenant = affaire.intervenant {
                    Label {
                        VStack(alignment: .leading, spacing: 2) {
                            ForEach(Array(affaire.intervenants.enumerated()), id: \.offset) { Text($0.element) }
                        }
                    } icon: {
                        Image(systemName: "wrench.and.screwdriver")
                    }
                    .elementIdentifie(
                        "affaire.intervenant",
                        lu: TextesPrestatairesAffaire.intervenant(intervenant, nombre: affaire.prestataires.count))
                }
            }
            .font(.subheadline)
            .foregroundStyle(palette.textMuted)
            LectureDetaillee(lecture: affaire.lecture)
        }
        .padding(.leading, affaire.urgente ? 12 : 0)
        .overlay(alignment: .leading) {
            if affaire.urgente { palette.danger.frame(width: 4).clipShape(.capsule) }
        }
    }
}
