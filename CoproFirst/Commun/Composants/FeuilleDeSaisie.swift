// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Le squelette d'une feuille de saisie, écrit une fois (#348) : sa pile de navigation, un
/// formulaire sur le fond de la page, la phrase du serveur en tête quand un envoi a échoué,
/// le titre et sa barre — `BoutonsFeuille`, à côté. Ce que la feuille ajoute
/// (fermeture retenue, tâche, confirmation) se pose sur elle. Le titre se lit toujours en entier : en ligne s'il
/// tient entre les deux boutons, sinon en tête du contenu (`TitreDeFeuille`, #911).
///
/// Un refus qui apparaît, ou revient à l'identique, se voit : la feuille remonte jusqu'à lui et
/// VoiceOver le dit (#903). Une feuille qui envoie sans `BoutonsFeuille` efface sa phrase avant
/// d'envoyer, sans quoi la même, redite, ne change rien.
struct FeuilleDeSaisie<Contenu: View, Barre: ToolbarContent>: View {
    let titre: String
    let erreur: String?
    /// Ce que la feuille, restée ouverte après un envoi réussi, demande encore (#924) ; un refus passe devant.
    var avertissement: String?
    /// Offre « Réessayer » sous la phrase.
    var reessayer: (() -> Void)?
    @ViewBuilder let contenu: () -> Contenu
    @ToolbarContentBuilder let barre: () -> Barre
    @Environment(\.dynamicTypeSize) private var taille
    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var mouvementReduit
    @State private var envois = EnvoisDeFeuille()
    @State private var largeur: CGFloat?
    @State private var montre: Refus?
    private var ancre: String { "feuille.erreur" }

    private struct Refus: Equatable {
        let phrase: String?
        let envoi: Int
    }

    /// Le titre que la barre couperait se lit en tête du contenu ; elle le garde pour elle, et ne le dessine plus.
    private var titreEnTete: Bool {
        TitreDeFeuille.enTete(
            titre, verbe: envois.verbe ?? TextesFeuille.enregistrer, largeur: largeur, taille: taille)
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { defilement in
                let refus = Refus(phrase: erreur ?? avertissement, envoi: envois.finis)
                formulaire
                    .task(id: refus) { await montrer(refus, par: defilement) }
            }
        }
        .onGeometryChange(for: CGFloat.self, of: \.size.width) { largeur = $0 }
        .environment(envois)
    }

    /// Le défilement le plus court : rien ne bouge quand la phrase est déjà à l'écran.
    private func montrer(_ refus: Refus, par defilement: ScrollViewProxy) async {
        guard let phrase = refus.phrase else {
            montre = nil
            return
        }
        // La tâche repart quand la feuille revient d'une page poussée : un refus déjà montré ne la fait plus bouger.
        // L'attente laisse la rangée entrer dans le formulaire ; un second changement dans la foulée l'annule.
        guard refus != montre, (try? await Task.sleep(for: .milliseconds(100))) != nil else { return }
        montre = refus
        withAnimation(mouvementReduit ? nil : .snappy) { defilement.scrollTo(ancre) }
        AccessibilityNotification.Announcement(phrase).post()
    }

    private var formulaire: some View {
        Form {
            if let erreur {
                Section {
                    MessageErreur(texte: erreur, reessayer: reessayer).listRowInsets(EdgeInsets()).id(ancre)
                }
                .listRowBackground(Color.clear)
            } else if let avertissement {
                Section {
                    Text(avertissement)
                        .font(.subheadline)
                        .foregroundStyle(palette.warningTexte)
                        .encartAvertissement()
                        .accessibilityIdentifier("feuille.avertissement")
                        .listRowInsets(EdgeInsets())
                        .id(ancre)
                }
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
