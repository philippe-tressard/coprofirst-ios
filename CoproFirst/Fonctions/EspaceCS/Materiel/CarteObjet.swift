// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// La carte d'une clé, d'un matériel ou d'un stock (`CarteObjet.svelte`) : le repère et le nom, l'état en
/// pastilles, puis — repliée — où elle est et LE geste du moment, en un appui ; dépliée, tout
/// le reste (`CorpsObjet`).
struct CarteObjet: View {
    let objet: ObjetCommun
    /// La fiche dépliée de la liste : une à la fois.
    @Binding var ouverte: Int?
    /// Un geste vole : rien d'autre ne part tant qu'il n'est pas revenu.
    let occupe: Bool
    /// …et c'est de cette fiche.
    let enVol: Bool
    let administrateur: Bool
    let porte: PorteMateriel
    let demander: (DemandeMateriel) -> Void
    @Environment(\.accessibilityReduceMotion) private var mouvementReduit

    private var deplie: Binding<Bool> {
        Binding(
            get: { ouverte == objet.id },
            set: { ouvrir in
                withAnimation(mouvementReduit ? nil : .snappy(duration: 0.25)) { ouverte = ouvrir ? objet.id : nil }
            })
    }

    var body: some View {
        Carte {
            VStack(alignment: .leading, spacing: 10) {
                EnTeteDepliable(
                    titre: TextesMateriel.titre(objet), deplie: deplie, deplier: TextesMateriel.deplier,
                    replier: TextesMateriel.replier)
                .accessibilityIdentifier("materiel.objet.\(objet.id)")
                FlowCapsules {
                    ForEach(objet.pastilles, id: \.nom) { pastille in
                        PastilleTeinte(libelle: pastille.libelle, badge: pastille.badge, compacte: true)
                            .accessibilityIdentifier("materiel.objet.\(objet.id).\(pastille.nom)")
                    }
                    if enVol { ProgressView().controlSize(.small) }
                }
                if deplie.wrappedValue {
                    CorpsObjet(objet: objet, administrateur: administrateur, porte: porte, demander: demander)
                        .transition(.opacity)
                } else {
                    ApercuObjet(objet: objet, demander: demander)
                }
            }
            // Un appui = un envoi : les gestes se figent, l'en-tête se déplie toujours.
            .environment(\.gestesFiges, occupe)
        }
    }
}

/// La carte repliée (`ApercuObjet.svelte`) : où elle se range, ou qui l'a, et le geste d'un appui.
private struct ApercuObjet: View {
    let objet: ObjetCommun
    let demander: (DemandeMateriel) -> Void
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                if objet.disponibles > 0 || objet.sorties.isEmpty {
                    Text(TextesMateriel.range(objet.ouSeRange))
                }
                ForEach(objet.sorties) { sortie in
                    Text(
                        sortie.moi
                            ? TextesMateriel.tenuParVous(depuis: FormatsDuSite.date(sortie.prisLe))
                            : TextesMateriel.enMain(sortie.nomEtFonction, depuis: FormatsDuSite.date(sortie.prisLe)))
                }
            }
            .font(.subheadline)
            .foregroundStyle(palette.text)
            if objet.vuDuMoment || objet.gesteDuMoment != nil {
                RangeeDeGestes {
                    switch objet.gesteDuMoment {
                    case .rendre(let mien):
                        BoutonGeste(
                            libelle: TextesMateriel.jeRends, objet: objet, nom: "rendre", principal: true
                        ) { demander(.geste(.rendre(sortie: mien.id))) }
                    case .prendre:
                        BoutonGeste(
                            libelle: TextesMateriel.jePrends, objet: objet, nom: "prendre", principal: true
                        ) { demander(.geste(.prendre(objet: objet.id, de: nil))) }
                    case .consommer: BoutonConsommer(objet: objet, demander: demander)
                    case nil: EmptyView()
                    }
                    if objet.vuDuMoment { BoutonVu(objet: objet, demander: demander) }
                }
            }
        }
    }
}

extension Detention {
    /// « Sacha Témoin (Jardinier) » : qui, et ce qu'il est pour la copropriété.
    var nomEtFonction: String { fonction.map { "\(nom) (\($0))" } ?? nom }
}

/// « J'en prends », repliée comme dépliée : un de moins au stock (#927).
struct BoutonConsommer: View {
    let objet: ObjetCommun
    let demander: (DemandeMateriel) -> Void

    var body: some View {
        BoutonGeste(libelle: TextesStock.jEnPrends, objet: objet, nom: "consommer", principal: true) {
            demander(.geste(.consommer(objet: objet.id)))
        }
    }
}

/// « Vu » en bouton de rangée : sur la carte repliée quand la tournée le réclame, et dépliée
/// quand la fiche n'a pas de prêt à offrir (#927).
struct BoutonVu: View {
    let objet: ObjetCommun
    let demander: (DemandeMateriel) -> Void

    var body: some View {
        BoutonGeste(libelle: TextesMateriel.vu, objet: objet, nom: "vu") { demander(.geste(.vu(objet: objet.id))) }
    }
}

/// Un geste d'un appui sur une fiche : un bouton du système, teinté à la charte, lu par
/// VoiceOver avec le repère (dix « Je prends » dans une liste ne se distinguent pas autrement),
/// grisé hors ligne et tant qu'un autre geste vole.
struct BoutonGeste: View {
    let libelle: String
    let objet: ObjetCommun
    /// Ce qui le nomme aux tests : `materiel.objet.<id>.<nom>`.
    let nom: String
    /// Qui a l'exemplaire visé : deux sorties d'une fiche ont chacune leur « Rendu » (#950).
    var detenteur: String?
    var principal = false
    /// Un geste qui ne se défait pas : à la teinte du danger.
    var danger = false
    let action: () -> Void
    @Environment(\.palette) private var palette
    @Environment(\.gestesFiges) private var fige

    var body: some View {
        Group {
            if principal {
                Button(libelle, action: action).buttonStyle(.borderedProminent)
            } else {
                Button(libelle, action: action).buttonStyle(.bordered)
            }
        }
        // Plein, le fond est celui des boutons pleins de la charte : le texte blanc s'y lit au sombre aussi.
        .tint(danger ? palette.danger : principal ? palette.primaryPlein : palette.primary)
        .disabled(fige)
        .gesteEnLigne()
        .accessibilityLabel(TextesMateriel.geste(libelle, sur: objet.repere, chez: detenteur))
        .accessibilityIdentifier("materiel.objet.\(objet.id).\(nom)")
    }
}

/// Des gestes côte à côte, l'un sous l'autre quand le texte grandit ou que la place manque.
struct RangeeDeGestes<Contenu: View>: View {
    @ViewBuilder let contenu: Contenu
    @Environment(\.dynamicTypeSize) private var taille

    var body: some View {
        if taille.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 8) { contenu }
        } else {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { contenu }
                VStack(alignment: .leading, spacing: 8) { contenu }
            }
        }
    }
}

extension EnvironmentValues {
    /// Un geste de « Matériel & clés » est parti : les autres attendent son retour.
    @Entry var gestesFiges = false
}
