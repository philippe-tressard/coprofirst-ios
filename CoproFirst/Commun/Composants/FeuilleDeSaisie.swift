// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Le squelette d'une feuille de saisie, écrit une fois (#348) : sa pile de navigation, un
/// formulaire sur le fond de la page, la phrase du serveur en tête quand un envoi a échoué,
/// le titre en ligne et sa barre — `BoutonsFeuille`, à côté. Ce que la feuille ajoute
/// (fermeture retenue, tâche, confirmation) se pose sur elle.
struct FeuilleDeSaisie<Contenu: View, Barre: ToolbarContent>: View {
    let titre: String
    let erreur: String?
    @ViewBuilder let contenu: () -> Contenu
    @ToolbarContentBuilder let barre: () -> Barre
    @Environment(\.dynamicTypeSize) private var taille
    @Environment(\.palette) private var palette

    /// Aux tailles d'accessibilité, la barre tronque le titre entre ses deux boutons (#900) : il se
    /// lit en tête du contenu, et la barre, qui le garde pour elle, ne le dessine plus.
    private var titreEnTete: Bool { taille.isAccessibilitySize }

    var body: some View {
        NavigationStack {
            Form {
                if let erreur {
                    Section { MessageErreur(texte: erreur).listRowInsets(EdgeInsets()) }
                        .listRowBackground(Color.clear)
                }
                // Sous la phrase du serveur : un titre de plusieurs lignes la pousserait hors de la feuille.
                if titreEnTete {
                    Section {
                        Text(titre)
                            .font(.titre(.title2))
                            .foregroundStyle(palette.text)
                            .accessibilityAddTraits(.isHeader)
                            .accessibilityIdentifier("feuille.titre")
                    }
                    .listRowBackground(Color.clear)
                }
                contenu()
            }
            .fondDeFormulaire()
            .voileEnDefilant(actif: titreEnTete)
            .navigationTitle(titre)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(content: barre)
            .toolbar {
                if titreEnTete {
                    // Une vue vide à la place du titre : `.toolbar(removing:)` n'est pas d'iOS 17.
                    ToolbarItem(placement: .principal) {
                        Text(verbatim: "").accessibilityHidden(true)
                    }
                }
            }
            .barreDeFeuille()
        }
    }
}
