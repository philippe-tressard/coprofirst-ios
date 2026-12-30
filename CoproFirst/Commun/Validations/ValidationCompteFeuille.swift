// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Approuver un compte (`ValidationCompte.svelte`) : la case « Nouvel Arrivant », qui
/// ouvre deux champs et déclenche l'accueil ; puis l'enregistrement. Ce que la personne a dit de son arrivée se
/// lit dessous (#837) : « J'emménage » coche la case, que le conseil peut décocher. Cochée d'avance, elle se voit
/// avant « Approuver », en haut de la feuille : le site la montre après les réponses, son bouton est au pied.
struct ValidationCompteFeuille: View {
    /// L'accueil demandé, les lots à ce nom de famille (`nil` : la résidence ne les sert pas), puis le rattachement
    /// de ceux de la société.
    typealias Validation = (
        AccueilArrivant?, _ lotsDuNom: LotsDuNomDuCompte?, _ rattacher: (@MainActor () async throws -> Void)?
    ) async throws -> PhraseAvis?

    let compte: CompteEnAttente
    /// La résidence partage l'accueil sur le groupe (`.accueilAuGroupe`) : la case se montre.
    let auGroupeOffert: Bool
    let valider: Validation
    let fait: (PhraseAvis?) -> Void
    /// `nil` : la résidence ne sert pas la déclaration, ou ce profil n'a pas de question.
    @State private var arrivee: ArriveeDuCompte?
    /// `nil` : la résidence ne les sert pas. Hors de l'arrivée : un mandataire n'a pas de question, et a des lots.
    @State private var lotsDuNom: LotsDuNomDuCompte?
    @State private var nouvelArrivant = CaseNouvelArrivant()
    @State private var accueil = AccueilArrivant()
    @State private var envoi = false
    @State private var erreur: String?
    @Environment(\.dismiss) private var fermer
    @Environment(\.palette) private var palette

    init(
        compte: CompteEnAttente, arrivee: ArriveeDuCompte? = nil, lotsDuNom: LotsDuNomDuCompte? = nil,
        auGroupeOffert: Bool = false, valider: @escaping Validation,
        fait: @escaping (PhraseAvis?) -> Void
    ) {
        self.compte = compte
        self.auGroupeOffert = auGroupeOffert
        self.valider = valider
        self.fait = fait
        _arrivee = State(initialValue: arrivee)
        _lotsDuNom = State(initialValue: lotsDuNom)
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
                if auGroupeOffert {
                    BienvenueAuGroupe(coche: $accueil.auGroupe, identifiant: "cs.validation.groupe")
                }
            }
            if let arrivee {
                Section(TextesArrivee.titreFiche) { ReponsesDuCompte(arrivee: arrivee) }
                if arrivee.lue?.lotsDeSociete.isEmpty == false {
                    Section(TextesArrivee.lotsDeSociete) { LotsDeLaSociete(arrivee: arrivee) }
                }
            }
            if let lotsDuNom, !lotsDuNom.vide {
                Section(TextesArrivee.lotsDuNom) { ChoixDesLotsDuNom(lots: lotsDuNom) }
            }
        } barre: {
            BoutonsFeuille(
                envoi: envoi, libelle: TextesEspaceCS.approuver, identifiant: "cs.validation.enregistrer",
                envoyer: envoyer)
        }
        .disabled(envoi)
        .task { await arrivee?.lire() }
        .task { await lotsDuNom?.lire() }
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
            fait(try await valider(nouvelArrivant.cochee ? accueil : nil, lotsDuNom, rattacher))
            fermer()
        } catch {
            withAnimation(.snappy) { erreur = ErreurService.depuis(error).phrase }
        }
    }
}
