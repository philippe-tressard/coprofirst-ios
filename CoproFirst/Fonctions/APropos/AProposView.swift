// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// « À propos » : ce que le pied de page du site dit sur chaque page — la résidence, le
/// « © », la version, puis « À propos de CoproFirst », « Logiciel libre », « Mentions
/// légales » et « Confidentialité ». Les deux derniers sont verrouillés sur le site (LCEN
/// art. 6, RGPD art. 13) : l'app les rend lisibles ici, sans passer par le navigateur.
struct AProposView: View {
    let installation: Installation
    @Environment(Parcours.self) private var parcours
    @Environment(\.palette) private var palette
    @State private var lu: AProposResidence?
    @State private var erreur: ErreurService?

    var body: some View {
        List {
            Section { marque }.listRowBackground(palette.surface)
            Section("Informations légales") {
                NavigationLink {
                    PageLegaleView(
                        titre: TextesDuPied.mentions.libelle, cle: .mentions, servi: lu?.mentionsLegales,
                        installation: installation, logicielLibre: true)
                } label: {
                    Label(TextesDuPied.mentions.libelle, systemImage: "building.columns")
                }
                .accessibilityIdentifier("a-propos.mentions")
                NavigationLink {
                    PageLegaleView(
                        titre: TextesDuPied.confidentialite.libelle, cle: .confidentialite, servi: lu?.confidentialite,
                        installation: installation)
                } label: {
                    Label(TextesDuPied.confidentialite.libelle, systemImage: "hand.raised")
                }
                .accessibilityIdentifier("a-propos.confidentialite")
            }
            .disabled(lu == nil)
            .listRowBackground(palette.surface)
            Section {
                lienExterne(TextesDuPied.site.libelle, aide: TextesDuPied.site.aide, vers: TextesDuPied.sitePlateforme)
                lienExterne(TextesDuPied.source.libelle, aide: TextesDuPied.source.aide, vers: TextesDuPied.depotSource)
                lienExterne(SourceDeLApp.libelle, aide: SourceDeLApp.aide, vers: SourceDeLApp.depot)
            } footer: {
                Text(SourceDeLApp.licence)
            }
            .listRowBackground(palette.surface)
            Section("Composants tiers") {
                ForEach(ComposantsTiers.tous) { composant in
                    NavigationLink {
                        LicencesTiercesView(composant: composant)
                    } label: {
                        LabeledContent(composant.nom, value: composant.licences)
                    }
                    .accessibilityIdentifier("apropos.composant.\(composant.nom)")
                }
            }
            .listRowBackground(palette.surface)
        }
        .scrollContentBackground(.hidden)
        .largeurDeLecture()
        .background(palette.bg)
        .navigationTitle("À propos")
        .navigationBarTitleDisplayMode(.inline)
        .overlay(alignment: .bottom) {
            if let erreur {
                MessageErreur(texte: erreur.phrase) { Task { await charger() } }.padding(Mise.marge)
            }
        }
        .task { await charger() }
    }

    /// Le logo et le nom, puis la mention : « © 2025–2026 · texte libre · app 0.1.0 ».
    private var marque: some View {
        HStack(spacing: 14) {
            LogoResidence(installation: installation)
                .frame(width: Mise.medaillon, height: Mise.medaillon)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(installation.nom).font(.titre(.headline)).foregroundStyle(palette.text)
                Text(mention).font(.footnote.monospacedDigit()).foregroundStyle(palette.textMuted)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("a-propos.mention")
    }

    private var mention: String {
        let annee = FormatsDuSite.annee(.now)
        var morceaux = [AProposResidence.mentionAnnee(debut: lu?.anneeDebut, courante: annee)]
        if let texte = lu?.texte { morceaux.append(texte) }
        if let version = SourceDeLApp.version() { morceaux.append("app \(version)") }
        return morceaux.joined(separator: Separateur.point)
    }

    @ViewBuilder
    private func lienExterne(_ libelle: String, aide: String, vers adresse: String) -> some View {
        if let destination = URL(string: adresse) {
            lien(libelle, aide: aide, vers: destination)
        }
    }

    private func lien(_ libelle: String, aide: String, vers destination: URL) -> some View {
        Link(destination: destination) {
            Label {
                HStack {
                    Text(libelle).foregroundStyle(palette.text)
                    Spacer()
                    Image(systemName: "arrow.up.right").font(.footnote).foregroundStyle(palette.textMuted)
                }
            } icon: {
                Image(systemName: "link")
            }
        }
        .accessibilityHint(aide)
    }

    private func charger() async {
        do {
            let reponse = try await parcours.serviceAPropos.aPropos(installation, langue: Langue.courante.rawValue)
            withAnimation(.snappy) {
                lu = reponse
                erreur = nil
            }
        } catch {
            withAnimation(.snappy) { erreur = ErreurService.depuis(error) }
        }
    }
}
