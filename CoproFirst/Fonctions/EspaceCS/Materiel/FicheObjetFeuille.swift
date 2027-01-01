// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// La fiche d'une clé ou d'un matériel, neuve ou corrigée (`FormulaireObjet.svelte`,
/// `ChampsObjet.svelte`) : un nom et un rangement suffisent ; le repère vide prend le suivant de
/// la série. Une fiche neuve reprend le type et le rangement de la précédente — on vide un tiroir.
///
/// Le rangement se dit en deux temps (#934) : son périmètre, choisi dans l'arbre des lieux et facultatif —
/// offert à une installation qui le lit seulement —, puis le lieu exact, en toutes lettres.
///
/// La correction n'envoie que ce qui a changé (`SaisieObjet.correction`). Ce qu'une clé ouvre et
/// les photos se règlent sur le site : la feuille le dit, et n'y touche pas.
struct FicheObjetFeuille: View {
    /// `nil` : une fiche neuve.
    let objet: ObjetCommun?
    let etat: EtatMateriel
    let porte: PorteMateriel
    @State private var saisie: SaisieObjet
    @State private var arbre = ArbreDesPerimetres([])
    @State private var envoi = false
    @State private var erreur: String?
    @FocusState private var nomActif: Bool
    @Environment(\.dismiss) private var fermer

    init(objet: ObjetCommun?, etat: EtatMateriel, porte: PorteMateriel) {
        self.objet = objet
        self.etat = etat
        self.porte = porte
        _saisie = State(initialValue: objet.map(SaisieObjet.init) ?? etat.ficheNeuve)
    }

    var body: some View {
        FeuilleDeSaisie(
            titre: objet == nil ? TextesSaisieMateriel.nouvelleFiche : TextesMateriel.corriger, erreur: erreur
        ) {
            if objet == nil {
                Section {
                    Picker(TextesMateriel.type, selection: $saisie.nature) {
                        ForEach(NatureObjet.creables) { Text(TextesSaisieMateriel.natureSeule($0)).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("materiel.fiche.type")
                }
            }
            Section(TextesSaisieMateriel.nom) {
                TextField(TextesSaisieMateriel.nomIndication(saisie.natureConnue), text: $saisie.libelle)
                    .focused($nomActif)
                    .accessibilityIdentifier("materiel.fiche.nom")
            }
            Section {
                if perimetreOffert {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(TextesSaisieMateriel.perimetre).styleLibelle()
                        ChoixPerimetres(arbre: arbre, choix: $saisie.perimetre, identifiant: "materiel.fiche.perimetre")
                    }
                    // Dans une liste, une étiquette range son épingle dans la colonne des icônes et tire le filet
                    // sous son texte : ici elle suit des pastilles, au bord de la rangée.
                    .labelStyle(EpingleAuBord())
                    .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
                }
                VStack(alignment: .leading, spacing: 8) {
                    // Sous le périmètre, le champ se nomme ; seul, la note de la section le dit.
                    if perimetreOffert { Text(TextesSaisieMateriel.lieuExact).styleLibelle() }
                    TextField(TextesSaisieMateriel.rangementIndication, text: $saisie.rangement, axis: .vertical)
                        .accessibilityIdentifier("materiel.fiche.rangement")
                }
                if !etat.rangements.isEmpty {
                    Picker(TextesSaisieMateriel.rangementsConnus, selection: $saisie.rangement) {
                        if !etat.rangements.contains(saisie.rangement) {
                            Text(TextesSaisieMateriel.choisir).tag(saisie.rangement)
                        }
                        ForEach(etat.rangements, id: \.self) { Text(verbatim: $0).tag($0) }
                    }
                    .accessibilityIdentifier("materiel.fiche.rangements")
                }
            } header: {
                Text(TextesSaisieMateriel.rangement)
            } footer: {
                if !perimetreOffert { Text(TextesSaisieMateriel.lieuExact) }
            }
            Section {
                if saisie.natureConnue == .consommable {
                    ChampNombre(
                        titre: TextesStock.quantite, nombre: $saisie.quantiteEcrite,
                        identifiant: "materiel.fiche.stock")
                } else if saisie.typeConnu {
                    Stepper(value: $saisie.quantite, in: saisie.nature.quantites) { quantite }
                        .accessibilityIdentifier("materiel.fiche.quantite")
                } else {
                    // Un type que l'app ne connaît pas (#927) : sa quantité se lit, et ne se règle pas ici.
                    quantite.accessibilityIdentifier("materiel.fiche.quantite.lue")
                }
            } footer: {
                Text(aideDeLaQuantite)
            }
            Section {
                TextField(TextesSaisieMateriel.repere, text: $saisie.repere)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .accessibilityIdentifier("materiel.fiche.repere")
            } header: {
                Text(TextesSaisieMateriel.repere)
            } footer: {
                Text(objet == nil ? TextesSaisieMateriel.repereVide : TextesSaisieMateriel.repereChange)
            }
            Section {
                TextField(TextesMateriel.note, text: $saisie.note, axis: .vertical)
                    .lineLimit(2...6)
                    .accessibilityIdentifier("materiel.fiche.note")
            } header: {
                Text(TextesMateriel.note)
            } footer: {
                Text(TextesSaisieMateriel.resteAuSite)
            }
        } barre: {
            BoutonsFeuille(
                envoi: envoi, actif: !saisie.incomplete(correction: objet != nil),
                identifiant: "materiel.fiche.enregistrer", envoyer: envoyer)
        }
        .disabled(envoi)
        .onAppear { nomActif = objet == nil }
        .task {
            // Sans l'arbre des lieux, pas de périmètre du rangement à choisir (#934), et la correction n'y touche pas.
            arbre = ArbreDesPerimetres((try? await porte.service.perimetres(porte.installation)) ?? [])
        }
    }

    /// L'arbre des lieux est lu : le périmètre du rangement se choisit.
    private var perimetreOffert: Bool { !arbre.noeuds.isEmpty }

    private var quantite: some View {
        LabeledContent(TextesSaisieMateriel.quantite) { Text(verbatim: String(saisie.quantite)) }
    }

    private var aideDeLaQuantite: String {
        switch saisie.natureConnue {
        case .consommable: TextesStock.quantiteAide
        case .cle, .materiel: TextesSaisieMateriel.quantiteAide
        case nil: TextesSaisieMateriel.quantiteAuSite
        }
    }

    private func envoyer() async {
        guard !saisie.incomplete(correction: objet != nil) else { return }
        envoi = true
        defer { envoi = false }
        do {
            if let objet {
                try await etat.corriger(objet, saisie, par: porte)
                porte.avis.direApresFermeture(TextesMateriel.ficheEnregistree)
            } else {
                try await etat.ajouter(saisie, par: porte)
                porte.avis.direApresFermeture(TextesMateriel.ficheAjoutee)
            }
            fermer()
        } catch {
            withAnimation(.snappy) { erreur = ErreurService.depuis(error).phrase }
        }
    }
}

/// L'épingle puis le lieu, côte à côte, comme hors d'une liste.
private struct EpingleAuBord: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            configuration.icon
            configuration.title
        }
    }
}
