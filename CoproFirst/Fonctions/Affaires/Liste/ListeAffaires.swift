// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// L'onglet Liste : les actualités et les affaires en cours — recherche au serveur,
/// filtre « Suivi », nature et portée ; un toucher ouvre l'affaire.
struct ListeAffaires: View {
    @Bindable var etat: EtatAffaires
    let installation: Installation
    let service: (any ServiceAffaires)?
    let ouvrir: (Affaire) -> Void
    let nouvelle: () -> Void
    @Environment(\.palette) private var palette

    var body: some View {
        List {
            Section {
                if etat.recherche.count >= EtatAffaires.rechercheMinimale, etat.archiveesTrouvees > 0 {
                    inclureArchives.rangeeDAffaire()
                }
                ForEach(lignes) { ligne in
                    switch ligne {
                    case .squelette:
                        CarteAffaireSquelette().rangeeDAffaire()
                    case .bandeauEpingle:
                        BandeauEpingle.Titre().rangeeDAffaire(fond: BandeauEpingle.Fond())
                    case .affaire(let affaire, let epinglee):
                        if epinglee {
                            carte(affaire).rangeeDAffaire(fond: BandeauEpingle.Fond())
                        } else {
                            carte(affaire).rangeeDAffaire()
                        }
                    }
                }
            } header: {
                PastillesDeSuivi(etat: etat)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .overlay { etatVide }
        .barreDeRecherche($etat.recherche, invite: Langue.texte("Rechercher un dossier"))
        .task(id: etat.recherche) { await etat.chercher(installation, avec: service) }
        .actualisable { await etat.charger(installation, avec: service) }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { MenuFiltresAffaires(etat: etat) }
        }
    }

    /// Une carte de la liste — un bouton plutôt qu'un lien : une liste ajouterait son chevron.
    private func carte(_ affaire: Affaire) -> some View {
        Button {
            ouvrir(affaire)
        } label: {
            CarteAffaire(affaire: affaire, archive: affaire.archivee)
        }
        .buttonStyle(StyleCarte())
        .rangeeChoisie(AffaireAOuvrir(id: affaire.id))
        .swipeActions(edge: .trailing) { actionArchiver(affaire) }
        .contextMenu { menu(affaire) }
        .accessibilityIdentifier("affaires.carte.\(affaire.numero)")
    }

    private enum Ligne: Identifiable {
        case squelette(Int)
        case bandeauEpingle
        /// `epinglee` : la carte se range sous le bandeau « Épinglé ».
        case affaire(Affaire, epinglee: Bool)

        var id: String {
            switch self {
            case .squelette(let n): "squelette-\(n)"
            case .bandeauEpingle: "bandeau-epingle"
            case .affaire(let affaire, _): "affaire-\(affaire.id)"
            }
        }
    }

    /// Les épinglées sous leur bandeau, puis le reste — hors d'une recherche (#701).
    private var lignes: [Ligne] {
        guard etat.phase != .chargement else { return (0..<4).map(Ligne.squelette) }
        let (epinglees, suite) = etat.liste.epingleesEnTete(recherche: etat.trouvees != nil)
        let enTete = epinglees.isEmpty ? [] : [Ligne.bandeauEpingle] + epinglees.map { .affaire($0, epinglee: true) }
        return enTete + suite.map { .affaire($0, epinglee: false) }
    }

    /// La recherche a trouvé des affaires archivées : on les propose, sans les imposer.
    private var inclureArchives: some View {
        Toggle(isOn: $etat.avecArchives.animation(.snappy)) {
            Label {
                Text("Inclure les archives (\(FormatsDuSite.nombre(etat.archiveesTrouvees)))")
            } icon: {
                Image(systemName: "archivebox")
            }
            .foregroundStyle(palette.text)
        }
        .tint(palette.primaryPlein)
        .padding(.horizontal, 4)
        .accessibilityIdentifier("affaires.inclureArchives")
    }

    @ViewBuilder
    private var etatVide: some View {
        if case .erreur(let erreur) = etat.phase {
            ContentUnavailableView {
                Label("Impossible d'afficher les dossiers", systemImage: "exclamationmark.triangle")
            } description: {
                Text(erreur.phrase)
            } actions: {
                Button("Réessayer") { Task { await etat.charger(installation, avec: service) } }
                    .buttonStyle(.plein)
                    .fixedSize()
            }
        } else if etat.phase == .pret, etat.liste.isEmpty {
            if etat.trouvees != nil {
                ContentUnavailableView {
                    Label("Aucun dossier trouvé", systemImage: "magnifyingglass")
                } description: {
                    Text("Essayez un autre mot, ou incluez les Archives.")
                }
            } else if !etat.rechercheEnCours {
                ContentUnavailableView {
                    Label("Aucun dossier", systemImage: "checkmark.bubble")
                } description: {
                    Text("Signalez un problème ou posez une question au conseil syndical.")
                } actions: {
                    Button("Nouveau dossier", action: nouvelle)
                        .buttonStyle(.plein)
                        .fixedSize()
                        .gesteEnLigne()
                }
            }
        }
    }

    @ViewBuilder
    private func actionArchiver(_ affaire: Affaire) -> some View {
        // Ce que le serveur permet à CE lecteur (`peut_archiver`) ; archiver, jamais supprimer.
        if affaire.peutArchiver, !affaire.archivee {
            Button {
                Task { await etat.archiver(affaire, dans: installation, avec: service) }
            } label: {
                Label("Archiver", systemImage: "archivebox")
            }
            .tint(palette.primaryPlein)
            .gesteEnLigne()
        }
    }

    @ViewBuilder
    private func menu(_ affaire: Affaire) -> some View {
        Button {
            UIPasteboard.general.string = affaire.numero
        } label: {
            Label("Copier le numéro", systemImage: "number")
        }
        if let adresse = CheminDuSite.adresse(affaire: affaire.id, sur: installation.adresse) {
            ShareLink(item: adresse) { Label("Partager le lien", systemImage: "square.and.arrow.up") }
        }
        actionArchiver(affaire)
    }
}

extension View {
    /// Une carte posée dans une liste : sans séparateur, sur le fond de la page.
    func rangeeDAffaire() -> some View {
        rangeeDAffaire(fond: Color.clear)
    }

    /// La même, sur un fond de rangée (le bandeau « Épinglé », #701).
    func rangeeDAffaire(fond: some View) -> some View {
        listRowSeparator(.hidden)
            .listRowBackground(fond)
            .listRowInsets(EdgeInsets(top: 6, leading: Mise.marge, bottom: 6, trailing: Mise.marge))
    }
}
