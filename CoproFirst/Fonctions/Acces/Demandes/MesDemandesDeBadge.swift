// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// « Mes demandes » (`MesDemandesAcces.svelte`) : chaque demande de badge ou de télécommande du compte, son
/// suivi tel que le serveur le dit, et « Ma liste est à jour » quand le conseil la fait relire. Les deux types
/// ensemble, sous chacun des deux onglets ; rien sans demande ni échec.
struct MesDemandesDeBadge: View {
    let demandes: [DemandeSuivie]
    /// La lecture a échoué : la section le dit, au lieu de se taire comme une liste vide.
    let illisibles: Bool
    let confirmer: (DemandeSuivie) async -> Void
    /// Un seul envoi à la fois, comme le site.
    @State private var envoi = false

    var body: some View {
        if illisibles || !demandes.isEmpty {
            Intertitre(titre: TextesDemandesDeBadge.mesDemandes)
            if illisibles {
                MessageErreur(texte: TextesDemandesDeBadge.illisibles)
            } else {
                Carte {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(demandes.enumerated()), id: \.element.id) { rang, demande in
                            if rang > 0 { Divider().padding(.vertical, 10) }
                            LigneDemande(demande: demande, envoi: envoi) {
                                envoi = true
                                await confirmer(demande)
                                envoi = false
                            }
                        }
                    }
                }
            }
        }
    }
}

private struct LigneDemande: View {
    let demande: DemandeSuivie
    let envoi: Bool
    let confirmer: () async -> Void
    @Environment(\.palette) private var palette
    @Environment(\.dynamicTypeSize) private var taille

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            tete
            Text(precisions).font(.footnote).foregroundStyle(palette.textMuted)
            if demande.saisieParLeConseil {
                Text(TextesDemandesDeBadge.saisieParLeConseil).font(.footnote).foregroundStyle(palette.textMuted)
            }
            if let remise = demande.remise {
                Text(remise).font(.subheadline).foregroundStyle(palette.text)
            }
            if let commentaire = demande.commentaire {
                Text(commentaire).font(.subheadline).foregroundStyle(palette.textMuted)
            }
            if let refus = demande.motifRefus {
                Text(TextesDemandesDeBadge.motifDuRefus(refus)).font(.subheadline).foregroundStyle(palette.text)
            }
            if demande.aVerifier { relecture }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// L'objet et son lot, puis le suivi : côte à côte, l'un sous l'autre quand le texte grandit.
    @ViewBuilder private var tete: some View {
        let titre = Text(intitule)
            .font(.subheadline)
            .foregroundStyle(palette.text)
            .accessibilityIdentifier("acces.demande.\(demande.id)")
        // Le libellé servi, sans teinte par état : la table des teintes du site (`TEINTES_SUIVI`) n'est pas publiée.
        let suivi = PastilleTeinte(libelle: demande.suiviLibelle, badge: "badge-gray", compacte: true)
            .accessibilityIdentifier("acces.demande.\(demande.id).suivi")
        if taille.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 6) {
                titre
                suivi
            }
        } else {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                titre.frame(maxWidth: .infinity, alignment: .leading)
                suivi
            }
        }
    }

    /// « **2 × Badge Vigik** — Logement 21 (lot 15) ».
    private var intitule: AttributedString {
        var objet = AttributedString(demande.objet)
        objet.inlinePresentationIntent = .stronglyEmphasized
        return objet + AttributedString(Separateur.tiret + demande.lot)
    }

    /// « Demandé le 28 déc. 2026 · motif : Perte · V-2101 ».
    private var precisions: String {
        [
            TextesDemandesDeBadge.demandeLe(FormatsDuSite.date(demande.creeLe)),
            demande.raison.map { TextesDemandesDeBadge.motif(RaisonDemande.libelle(servie: $0)) },
            demande.codes.isEmpty ? nil : demande.codes.joined(separator: ", "),
        ]
        .compactMap { $0 }
        .joined(separator: Separateur.point)
    }

    private var relecture: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(TextesDemandesDeBadge.listeARelire).font(.subheadline).foregroundStyle(palette.text)
            Button(TextesDemandesDeBadge.listeAJour) { Task { await confirmer() } }
                .buttonStyle(.contour)
                .disabled(envoi)
                .gesteEnLigne()
                .accessibilityIdentifier("acces.demande.\(demande.id).liste")
        }
        .encartAvertissement()
        .padding(.top, 4)
    }
}
