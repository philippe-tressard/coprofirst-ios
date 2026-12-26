// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// La fiche d'un lot (`FicheLot.svelte`) : le bien selon le règlement, puis tout ce qui s'y rattache — les
/// personnes, avec ou sans compte, les baux, les mandats, les badges, les dossiers et les documents.
struct FicheDeLotView: View {
    let fiche: FicheDeLot
    let source: SourceDesFiches
    @Environment(\.palette) private var palette

    var body: some View {
        CadreDeFiche(titre: fiche.nom, sousTitre: fiche.situation, aVerifier: fiche.aVerifier) {
            if let nature = fiche.nature { PastilleTeinte(libelle: nature, badge: "badge-blue", compacte: true) }
        } sections: {
            SectionDeFiche(titre: TextesFiches.bien) { bien }
            SectionDeFiche(
                titre: TextesFiches.personnesLiees, compte: fiche.personnes.count, vide: fiche.personnes.isEmpty,
                messageVide: TextesFiches.aucuneLiaison
            ) {
                ForEach(Array(fiche.personnes.enumerated()), id: \.offset) { _, personne in carte(personne) }
            }
            SectionBaux(baux: fiche.baux, sansLot: true, source: source)
            SectionDeFiche(titre: TextesFiches.mandats, compte: fiche.mandats.count) {
                CartesDesMandats(mandats: fiche.mandats, sansLot: true, source: source)
            }
            SectionAcces(acces: fiche.acces, vers: .porteur, source: source)
            SectionDossiers(dossiers: fiche.dossiers, sansLot: true, source: source)
            SectionDeFiche(
                titre: TextesFiches.documents, compte: fiche.documents.count, vide: fiche.documents.isEmpty,
                messageVide: TextesFiches.aucunDocument
            ) {
                Carte {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(fiche.documents) { document in
                            VStack(alignment: .leading, spacing: 1) {
                                Text(document.titre).font(.body).foregroundStyle(palette.text)
                                Text(TextesFiches.publieLe(document.date))
                                    .font(.footnote).foregroundStyle(palette.textMuted)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }
        }
    }

    private var bien: some View {
        Carte {
            VStack(alignment: .leading, spacing: 10) {
                CaracteristiquesDuLot(
                    lot: fiche.lot, avant: fiche.lot.batimentNom.map { [(TextesFiches.batiment, $0)] } ?? [])
                if !fiche.tantiemes.isEmpty {
                    LigneFiche(libelle: TextesFiches.tantiemes, valeur: fiche.tantiemes.joined(separator: "\n"))
                }
                if let explication = fiche.explication {
                    Text(explication).font(.footnote).foregroundStyle(palette.textMuted)
                }
                if let montrer = source.versLePlan, source.installation.sert(.planDuConseil) {
                    lienVersLePlan { montrer(fiche.lot.id) }
                }
            }
        }
    }

    /// « Voir sur le plan des lots » (`lienDuPlan` du site) : l'onglet du plan, ce lot allumé.
    private func lienVersLePlan(_ geste: @escaping () -> Void) -> some View {
        Button(action: geste) {
            Label(TextesFiches.voirSurLePlan, systemImage: "building.2")
                .font(.subheadline.weight(.semibold))
                .frame(minHeight: Mise.cible)
        }
        .tint(palette.primary)
        .elementIdentifie("fiche.plan", lu: TextesFiches.voirSurLePlan)
    }

    private func carte(_ personne: PersonneDeFiche) -> some View {
        Carte {
            VStack(alignment: .leading, spacing: 8) {
                LigneVersFiche(
                    libelle: personne.lien ?? TextesFiches.personne, personne: personne, source: source)
                if !personne.autresLots.isEmpty {
                    LigneFiche(
                        libelle: TextesFiches.autresLots, valeur: personne.autresLots.joined(separator: ", "))
                }
                CoordonneesDePersonne(personne: personne)
            }
        }
    }
}
