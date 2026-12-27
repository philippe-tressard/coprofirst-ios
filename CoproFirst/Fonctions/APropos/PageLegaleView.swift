// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Un texte légal de la résidence (`PageLegale.svelte`) : le HTML servi, rendu en texte riche,
/// sous l'avis servi quand il y en a un ; son lien montre ici la version qui fait foi. Les
/// mentions légales finissent, comme sur le site, par « Logiciel libre ».
struct PageLegaleView: View {
    let titre: String
    let cle: CleLegale
    /// Lu d'avance par « À propos », dans la langue de l'interface.
    let servi: TexteLegal?
    let installation: Installation
    var logicielLibre = false
    @Environment(Parcours.self) private var parcours
    @Environment(\.palette) private var palette
    /// La version qui fait foi, une fois son lien touché.
    @State private var quiFaitFoi: TexteLegal?
    @State private var erreur: ErreurService?

    private var affiche: TexteLegal? { quiFaitFoi ?? servi }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if let affiche, let avis = affiche.avis {
                    avisDeLangue(avis, lien: affiche.lienQuiFaitFoi, vers: affiche.faitFoi)
                }
                if let erreur { MessageErreur(texte: erreur.phrase) }
                if let affiche, case let texte = TexteRiche(html: affiche.html), !texte.vide {
                    texte.font(.body).foregroundStyle(palette.text).tint(palette.primary).textSelection(.enabled)
                        // La langue du TEXTE, pas de l'interface (`lang="fr"` au site). Son
                        // effet sur la voix de VoiceOver n'est pas vérifié.
                        .environment(\.locale, Locale(identifier: affiche.langue))
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("a-propos.texte-legal")
                } else {
                    Text("La résidence n'a pas encore publié ce texte.")
                        .font(.body).foregroundStyle(palette.textMuted)
                }
                if logicielLibre {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(TextesDuPied.source.libelle).font(.titre(.title3)).foregroundStyle(palette.text)
                            .accessibilityAddTraits(.isHeader)
                        Text(
                            (try? AttributedString(
                                markdown: Langue.texte(
                                    """
                                    Ce site et cette app reposent sur **\(TextesDuPied.nomPlateforme)**, distribué \
                                    sous la [\(TextesDuPied.licenceNom)](\(TextesDuPied.licenceURL)) \
                                    (\(TextesDuPied.licenceSPDX)) : chacun peut l'utiliser, l'étudier, le modifier \
                                    et le redistribuer, à condition de publier ses modifications sous la même \
                                    licence. Le code est sur [GitHub](\(TextesDuPied.depotSource)).
                                    """))) ?? AttributedString(TextesDuPied.licenceNom)
                        )
                        .font(.body).foregroundStyle(palette.text).tint(palette.primary)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Mise.marge)
        }
        .background(palette.bg)
        .navigationTitle(titre)
        .navigationBarTitleDisplayMode(.inline)
    }

    /// L'avis servi (texte resté en français, ou traduction qui ne fait pas foi) et son lien.
    private func avisDeLangue(_ avis: String, lien: String?, vers langue: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(avis).font(.footnote).italic().foregroundStyle(palette.textMuted)
                .accessibilityIdentifier("a-propos.avis-langue")
            if let lien {
                Button {
                    Task { await lire(langue) }
                } label: {
                    Text(lien).font(.footnote.weight(.semibold))
                        .frame(minHeight: Mise.cible, alignment: .leading)
                        .contentShape(.rect)
                }
                .tint(palette.primary)
                .accessibilityIdentifier("a-propos.version-qui-fait-foi")
            }
        }
    }

    private func lire(_ langue: String) async {
        do {
            let lu = try await parcours.serviceAPropos.texteLegal(cle, langue: langue, dans: installation)
            withAnimation(.snappy) {
                quiFaitFoi = lu
                erreur = nil
            }
        } catch {
            withAnimation(.snappy) { erreur = ErreurService.depuis(error) }
        }
    }
}
