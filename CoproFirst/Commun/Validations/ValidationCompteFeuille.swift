// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Approuver un compte (`ValidationCompte.svelte`) : la case « Nouvel Arrivant », qui
/// ouvre deux champs et déclenche l'accueil ; puis l'enregistrement. Ce que la personne a dit de son arrivée se
/// lit dessous (#837) : « J'emménage » coche la case, que le conseil peut décocher. Cochée d'avance, elle se voit
/// avant « Approuver », en haut de la feuille : le site la montre après les réponses, son bouton est au pied.
struct ValidationCompteFeuille: View {
    /// L'accueil demandé, puis le rattachement des lots cochés de la société.
    typealias Validation = (
        AccueilArrivant?, _ rattacher: (@MainActor () async throws -> Void)?
    ) async throws -> PhraseAvis?

    let compte: CompteEnAttente
    let valider: Validation
    let fait: (PhraseAvis?) -> Void
    /// `nil` : la résidence ne sert pas la déclaration, ou ce profil n'a pas de question.
    @State private var arrivee: ArriveeDuCompte?
    @State private var nouvelArrivant = CaseNouvelArrivant()
    @State private var accueil = AccueilArrivant()
    @State private var envoi = false
    @State private var erreur: String?
    @Environment(\.dismiss) private var fermer
    @Environment(\.palette) private var palette

    init(
        compte: CompteEnAttente, arrivee: ArriveeDuCompte? = nil,
        valider: @escaping Validation,
        fait: @escaping (PhraseAvis?) -> Void
    ) {
        self.compte = compte
        self.valider = valider
        self.fait = fait
        _arrivee = State(initialValue: arrivee)
    }

    var body: some View {
        FeuilleDeSaisie(titre: compte.nomAffiche, erreur: erreur) {
            Section {
                Toggle(isOn: $nouvelArrivant.cochee.animation(.snappy)) {
                    Label(TextesComptesCS.nouvelArrivant, systemImage: "house")
                        .font(.headline)
                }
                .tint(palette.primaryPlein)
                .accessibilityIdentifier("cs.validation.nouvel-arrivant")
            } footer: {
                let miseEnGarde = Text(TextesComptesCS.nouvelArrivantMiseEnGarde).italic()
                Text("\(TextesComptesCS.nouvelArrivantAide) \(miseEnGarde)")
            }
            if nouvelArrivant.cochee {
                Section {
                    LabeledContent(TextesComptesCS.batimentLogement) {
                        TextField(TextesComptesCS.batimentIndication, text: $accueil.batiment)
                            .multilineTextAlignment(.trailing)
                    }
                    LabeledContent(TextesComptesCS.ancienResident) {
                        TextField(TextesComptesCS.ancienResidentIndication, text: $accueil.ancienResident)
                            .multilineTextAlignment(.trailing)
                    }
                }
                .transition(.opacity)
            }
            if let arrivee {
                Section(TextesArrivee.titreFiche) { ReponsesDuCompte(arrivee: arrivee) }
                if arrivee.lue?.lotsDeSociete.isEmpty == false {
                    Section {
                        LotsDeLaSociete(arrivee: arrivee)
                    } header: {
                        Text(TextesArrivee.lotsDeSociete)
                    } footer: {
                        Text(TextesArrivee.lotsDeSocieteAide)
                    }
                }
            }
        } barre: {
            BoutonsFeuille(
                envoi: envoi, libelle: TextesEspaceCS.approuver, identifiant: "cs.validation.enregistrer",
                envoyer: envoyer)
        }
        .disabled(envoi)
        .task { await arrivee?.lire() }
        .onChange(of: arrivee?.lue) { avant, lue in
            withAnimation(.snappy) { nouvelArrivant.suivre(lue, apres: avant) }
        }
    }

    /// Les lots cochés de la société, à rattacher une fois le compte validé.
    private var rattacher: (@MainActor () async throws -> Void)? {
        guard let arrivee, !arrivee.retenus.isEmpty else { return nil }
        return { try await arrivee.rattacher() }
    }

    private func envoyer() async {
        envoi = true
        defer { envoi = false }
        do {
            fait(try await valider(nouvelArrivant.cochee ? accueil : nil, rattacher))
            fermer()
        } catch {
            withAnimation(.snappy) { erreur = ErreurService.depuis(error).phrase }
        }
    }
}
