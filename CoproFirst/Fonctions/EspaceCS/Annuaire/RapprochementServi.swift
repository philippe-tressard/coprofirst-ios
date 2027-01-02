// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Ce que le serveur a rapproché de la saisie (`CarteMembre.svelte`) : l'inscrit lié, nommé (#924), et « Délier », ou
/// la phrase qui dit qu'aucun ne l'est — tue tant qu'une question est en route —, et le logement (conseil).
struct RapprochementServi<Membre: FicheAnnuaire>: View {
    let fiche: SaisieDeFiche<Membre>
    @Environment(\.palette) private var palette
    @Environment(\.dynamicTypeSize) private var taille

    /// Déliée à l'instant, la fiche le dit sans expliquer quoi corriger.
    private var aucun: String? {
        if fiche.membre.lien.retire { return TextesAnnuaireCS.aucunInscritLie }
        return fiche.aucunInscrit ? TextesAnnuaireCS.aucunInscritTrouve : nil
    }

    var body: some View {
        let lie = fiche.membre.lien.userId != nil
        let batiment = fiche.membre.batimentNom?.nulSiVide
        if lie || aucun != nil || batiment != nil {
            Section {
                if lie {
                    // Au très grand texte, « Délier » passe sous le lien : la rangée ne tient plus les deux.
                    let rangee =
                        taille.isAccessibilitySize
                        ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                        : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))
                    let inscrit = TextesAnnuaireCS.inscritLie(fiche.membre.lien.inscrit)
                    rangee {
                        Label(inscrit, systemImage: "link")
                            .elementIdentifie("cs.feuille.inscrit-lie", lu: inscrit)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Button(TextesAnnuaireCS.delier) {
                            withAnimation(.snappy) { fiche.delier() }
                        }
                        .buttonStyle(.borderless)
                        .foregroundStyle(palette.primary)
                        .accessibilityIdentifier("cs.feuille.delier")
                    }
                } else if let aucun {
                    Label(aucun, systemImage: "person.crop.circle.badge.questionmark")
                        .elementIdentifie("cs.feuille.aucun-inscrit", lu: aucun)
                }
                if let batiment {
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
struct RapprochementDeLaSaisie<Membre: FicheAnnuaire>: ViewModifier {
    let fiche: SaisieDeFiche<Membre>

    func body(content: Content) -> some View {
        content
            .onChange(of: fiche.membre.prenom) { fiche.frappe(.prenom) }
            .onChange(of: fiche.membre.nom) { fiche.frappe(.nom) }
            .task(id: fiche.rapprochement.question) { await fiche.demander() }
    }
}
