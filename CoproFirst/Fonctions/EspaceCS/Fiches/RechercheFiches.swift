// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import SwiftUI

/// La recherche des fiches (`RechercheFiches.svelte`) : ce qu'on cherche, la frappe, qui trie ce qui est déjà
/// là, et les filtres, que le serveur applique ensemble. Deux filtres changés coup sur coup : `.task(id:)`
/// abandonne la première demande, seule la dernière réponse s'affiche.
struct RechercheFiches: View {
    let source: SourceDesFiches
    let actualisation: Int
    @State private var criteres = CriteresFiches()
    @State private var texte = ""
    @State private var lue: Lue?
    @State private var erreur: String?
    @State private var attend = true
    @State private var essai = 0
    @Environment(\.palette) private var palette

    /// Une réponse et ce qu'elle répond : le compte ne dit pas « lots » sur une liste de personnes.
    private struct Lue {
        var objet: CriteresFiches.Objet { demande.criteres.objet }
        let demande: Demande
        let trouvees: FichesTrouvees
    }

    private struct Demande: Hashable {
        let criteres: CriteresFiches
        let actualisation: Int
        let essai: Int
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ChampRecherche(texte: $texte, indication: TextesFiches.recherche, identifiant: "fiches.recherche")
            Picker(TextesFiches.chercher, selection: $criteres.objet) {
                Text(TextesFiches.personnes).tag(CriteresFiches.Objet.personnes)
                Text(TextesFiches.lots).tag(CriteresFiches.Objet.lots)
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("fiches.objet")
            FiltresFiches(criteres: $criteres, proposes: lue?.trouvees ?? FichesTrouvees())
            resultats
        }
        .sensoryFeedback(.selection, trigger: criteres)
        .task(id: demande) { await chercher(demande) }
    }

    private var demande: Demande { Demande(criteres: criteres, actualisation: actualisation, essai: essai) }

    @ViewBuilder private var resultats: some View {
        if let erreur {
            MessageErreur(texte: erreur) { essai += 1 }
        } else if let lue {
            let lignes = lue.trouvees.lignes(contenant: texte)
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Text(TextesFiches.nombre(lignes.count, lue.objet))
                        .font(.footnote)
                        .foregroundStyle(palette.textMuted)
                        .contentTransition(.numericText())
                        .accessibilityIdentifier("fiches.compte")
                    Spacer(minLength: 8)
                    if criteres.filtres {
                        Button(TextesFiches.effacer) { criteres.effacer() }
                            .font(.footnote.weight(.semibold))
                            .tint(palette.primary)
                            .frame(minHeight: Mise.cible)
                            .accessibilityIdentifier("fiches.effacer")
                    }
                }
                if lignes.isEmpty {
                    ContentUnavailableView(
                        lue.objet == .lots ? TextesFiches.aucunLot : TextesFiches.aucunePersonne,
                        systemImage: "person.text.rectangle", description: Text(TextesFiches.rien))
                }
                LazyVStack(spacing: 10) {
                    ForEach(lignes, id: \.self) { ligne in RangeeDeFiche(ligne: ligne) }
                }
            }
            .opacity(attend ? 0.5 : 1)
            .animation(.snappy(duration: 0.2), value: attend)
            .animation(.snappy(duration: 0.2), value: lignes)
        } else {
            VStack(spacing: 10) {
                ForEach(0..<4, id: \.self) { _ in RangeeDeFiche(ligne: Self.squelette) }
            }
            .redacted(reason: .placeholder)
            .allowsHitTesting(false)
            .accessibilityLabel("Chargement")
        }
    }

    private func chercher(_ demande: Demande) async {
        // Au retour d'une fiche, la tâche repart : la liste répond déjà à cette demande, rien ne se relit.
        guard lue?.demande != demande || erreur != nil else {
            attend = false
            return
        }
        attend = true
        do {
            let recues = try await source.service.rechercherFiches(demande.criteres, dans: source.installation)
            guard !Task.isCancelled else { return }
            lue = Lue(demande: demande, trouvees: recues)
            erreur = nil
        } catch {
            guard !Task.isCancelled else { return }
            erreur = ErreurService.phrase(error, sinon: TextesFiches.erreurListe)
        }
        attend = false
    }

    private static let squelette = FicheTrouvee(
        cible: nil,
        titre: "Prénom Nom",  // langue : squelette masqué (redacted), jamais lu
        sousTitre: "Une situation")  // langue : squelette masqué (redacted), jamais lu
}

/// Une personne ou un lot trouvé : son titre, « Sans compte », ce qui est à vérifier, puis sa situation et
/// ses liens. Un toucher ouvre la fiche que la ligne SERT.
private struct RangeeDeFiche: View {
    let ligne: FicheTrouvee
    @Environment(\.palette) private var palette

    var body: some View {
        if let cible = ligne.cible {
            LienDeFiche(valeur: cible) { carte }
                .buttonStyle(StyleCarte())
                .rangeeChoisie(cible)
                .accessibilityIdentifier("fiches.ligne.\(cible.identifiant)")
        } else {
            carte
        }
    }

    private var carte: some View {
        Carte {
            VStack(alignment: .leading, spacing: 5) {
                FlowCapsules {
                    Text(ligne.titre).font(.headline).foregroundStyle(palette.text)
                    if ligne.sansCompte {
                        PastilleTeinte(libelle: TextesBadgesCS.sansCompte, badge: "badge-gray", compacte: true)
                    }
                    if ligne.aVerifier > 0 {
                        PastilleTeinte(
                            libelle: TextesFiches.nombreAVerifier(ligne.aVerifier), badge: "badge-orange",
                            compacte: true)
                    }
                }
                if let sousTitre = ligne.sousTitre {
                    Text(sousTitre).font(.subheadline).foregroundStyle(palette.textMuted)
                }
                if !ligne.liens.isEmpty {
                    Text(ligne.liens.joined(separator: Separateur.point))
                        .font(.subheadline).foregroundStyle(palette.textMuted)
                }
            }
            .multilineTextAlignment(.leading)
        }
    }
}
