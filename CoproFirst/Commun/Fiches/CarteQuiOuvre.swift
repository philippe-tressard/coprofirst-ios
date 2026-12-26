// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Une personne qu'une carte nomme, et à quel titre : « Copropriétaire », « Porteur », « Auteur ».
struct NomDeFiche: Hashable {
    let libelle: String
    let personne: PersonneDeFiche
}

/// Une carte d'une fiche — un lot, un badge, un dossier — et les personnes qu'elle nomme (#755). Un nom qui
/// a une fiche, avec ou sans compte, y mène, sauf celui de la fiche qu'on lit (`PersonneFiche.svelte` du site) :
/// - aucun nom à ouvrir : la carte ENTIÈRE est le lien, les noms s'y lisent ;
/// - un nom au moins : le lien prend le haut de la carte, puis chaque nom sa ligne — jamais une cible dans
///   une cible, qui se rate au doigt.
struct CarteQuiOuvre<Contenu: View>: View {
    /// Ce que la carte ouvre ; `nil` : elle ne se touche pas, ses noms seuls.
    let etape: EtapeDeFiche?
    let noms: [NomDeFiche]
    let source: SourceDesFiches
    let identifiant: String
    /// Vrai : les noms se lisent dans le contenu ; faux : la carte les pose dessous.
    @ViewBuilder let contenu: (Bool) -> Contenu
    @Environment(\.ficheLue) private var lue
    @Environment(\.ficheDeSoi) private var deSoi

    /// Sur sa propre fiche, une carte n'ouvre que ses dossiers : la fiche d'un lot ne lui est pas ouverte.
    private var ouverte: EtapeDeFiche? {
        if deSoi, case .fiche = etape { return nil }
        return etape
    }

    var body: some View {
        if NomDeFiche.ouvrables(noms, depuis: lue) {
            Carte {
                VStack(alignment: .leading, spacing: 8) {
                    if let ouverte {
                        LienDansLaFiche(etape: ouverte, source: source) {
                            AvecChevron { texte(avecNoms: false).frame(maxWidth: .infinity, alignment: .leading) }
                        }
                        .buttonStyle(StyleAppui())
                        .accessibilityIdentifier(identifiant)
                    } else {
                        texte(avecNoms: false)
                    }
                    ForEach(Array(noms.enumerated()), id: \.offset) { _, nom in
                        LigneVersFiche(libelle: nom.libelle, personne: nom.personne, source: source)
                    }
                }
            }
        } else if let ouverte {
            LienDansLaFiche(etape: ouverte, source: source) { Carte { texte(avecNoms: true) } }
                .buttonStyle(StyleCarte())
                .accessibilityIdentifier(identifiant)
        } else {
            Carte { texte(avecNoms: true) }
        }
    }

    private func texte(avecNoms: Bool) -> some View {
        contenu(avecNoms)
            .multilineTextAlignment(.leading)
            // Au très grand texte, la dernière ligne d'une carte-lien se coupait.
            .fixedSize(horizontal: false, vertical: true)
    }
}

extension NomDeFiche {
    /// Un nom au moins mène ailleurs qu'à la fiche qu'on lit.
    static func ouvrables(_ noms: [NomDeFiche], depuis lue: FicheAOuvrir?) -> Bool {
        noms.contains { nom in nom.personne.fiche.map { $0 != lue } ?? false }
    }
}

/// Ce qui ouvre une fiche depuis l'intérieur d'une carte : le chevron le dit, la cible fait 44 points.
struct AvecChevron<Contenu: View>: View {
    @ViewBuilder let contenu: () -> Contenu
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 8) {
            contenu()
            Image(systemName: "chevron.forward")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(palette.primary)
                .accessibilityHidden(true)
        }
        .frame(minHeight: Mise.cible)
        .contentShape(.rect)
    }
}
