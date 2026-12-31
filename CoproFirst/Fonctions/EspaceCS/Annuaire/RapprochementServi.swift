// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Ce que le serveur a rapproché de la saisie (`CarteMembre.svelte`) : l'inscrit lié et « Délier », ou la phrase
/// qui dit qu'aucun ne l'est — tue tant qu'une question est en route —, et le logement (conseil).
struct RapprochementServi: View {
    @Binding var saisie: RapprochementEnSaisie
    @Binding var lien: Int?
    let prenom: String?
    let nom: String?
    let batiment: String?
    @Environment(\.palette) private var palette
    @Environment(\.dynamicTypeSize) private var taille

    var body: some View {
        let aucun = saisie.sansCorrespondance(prenom: prenom, nom: nom, lien: lien)
        if lien != nil || aucun || batiment?.nulSiVide != nil {
            Section {
                if lien != nil {
                    // Au très grand texte, « Délier » passe sous le lien : la rangée ne tient plus les deux.
                    let rangee =
                        taille.isAccessibilitySize
                        ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                        : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))
                    rangee {
                        Label(TextesAnnuaireCS.inscritLie, systemImage: "link")
                            .elementIdentifie("cs.feuille.inscrit-lie", lu: TextesAnnuaireCS.inscritLie)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Button(TextesAnnuaireCS.delier) {
                            withAnimation(.snappy) { saisie.delier(&lien) }
                        }
                        .buttonStyle(.borderless)
                        .foregroundStyle(palette.primary)
                        .accessibilityIdentifier("cs.feuille.delier")
                    }
                } else if aucun {
                    Label(TextesAnnuaireCS.aucunInscritLie, systemImage: "person.crop.circle.badge.questionmark")
                        .elementIdentifie("cs.feuille.aucun-inscrit", lu: TextesAnnuaireCS.aucunInscritLie)
                }
                if let batiment = batiment?.nulSiVide {
                    let logement = TextesAnnuaireCS.batiment(batiment)
                    Label(logement, systemImage: "building.2")
                        .elementIdentifie("cs.feuille.logement", lu: logement)
                }
            }
            .font(.subheadline)
            .foregroundStyle(palette.textMuted)
            .transition(.opacity)
        }
    }
}

/// Le rapprochement d'une SAISIE (pas celui de l'ouverture), à la règle de `RapprochementEnSaisie` : à chaque
/// frappe du prénom ou du nom, le lien trouvé en chemin se défait puis, après une courte pause, la question part
/// au serveur — seule la DERNIÈRE réponse compte, la question d'avant est annulée (`Question.poser`). Un échec ne
/// s'annonce pas, comme sur le site — le `PUT` refait le rapprochement, rien ne se perd —, mais il rend la main à
/// la saisie : l'écran redit « Aucun inscrit lié… » au lieu de se taire.
struct RapprochementDeLaSaisie: ViewModifier {
    let prenom: String?
    let nom: String?
    @Binding var saisie: RapprochementEnSaisie
    @Binding var lien: Int?
    let rapprocher: (RapprochementEnSaisie.Question) async throws -> Rapprochement
    let loger: (Rapprochement) -> Void
    @State private var question: RapprochementEnSaisie.Question?

    func body(content: Content) -> some View {
        content
            .onChange(of: prenom) { frappe(.prenom) }
            .onChange(of: nom) { frappe(.nom) }
            .task(id: question) {
                guard let question else { return }
                let issue = await question.poser(rapprocher)
                withAnimation(.snappy) {
                    switch issue {
                    case .annulee: break
                    case .echec: saisie.echec(de: question)
                    case .trouve(let trouve):
                        if let logement = saisie.reponse(a: question, trouve, lien: &lien) { loger(logement) }
                    }
                }
            }
    }

    private func frappe(_ champ: ChampDuNom) {
        question = saisie.frappe(champ, prenom: prenom, nom: nom, lien: &lien)
    }
}
