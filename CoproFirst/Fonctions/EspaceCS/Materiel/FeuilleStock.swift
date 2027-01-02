// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Un nombre écrit au pavé numérique, pour un stock : de 0 à 999, un sélecteur à deux boutons n'y suffit
/// pas. `nil` tant que le champ ne porte pas un nombre entier.
struct ChampNombre: View {
    let titre: String
    @Binding var nombre: Int?
    let identifiant: String
    @State private var texte: String

    init(titre: String, nombre: Binding<Int?>, identifiant: String) {
        self.titre = titre
        _nombre = nombre
        self.identifiant = identifiant
        _texte = State(initialValue: nombre.wrappedValue.map { String($0) } ?? "")
    }

    var body: some View {
        LabeledContent(titre) {
            TextField(titre, text: $texte, prompt: Text(verbatim: "0"))
                .keyboardType(.numberPad)
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
                .frame(minHeight: Mise.cible)
                .onChange(of: texte) { nombre = SaisieStock.lire(texte) }
                .accessibilityIdentifier(identifiant)
        }
    }
}

/// « Réapprovisionner » (`FormulaireStock.svelte`, #927) : ce qu'on ajoute au stock. Au-delà de ce qu'un stock
/// peut tenir, la feuille dit la limite sous le champ (#939).
struct FeuilleStock: View {
    let objet: ObjetCommun
    let etat: EtatMateriel
    let porte: PorteMateriel
    @State private var nombre: Int?
    @State private var envoi = false
    @State private var erreur: String?
    @FocusState private var actif: Bool
    @Environment(\.dismiss) private var fermer
    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var mouvementReduit
    private static let limite = "materiel.stock.limite"

    /// La fiche telle qu'elle est DEVENUE : un refus a relu la liste, la place qui reste a pu changer.
    private var fiche: ObjetCommun { etat.objets?.first { $0.id == objet.id } ?? objet }
    private var saisie: SaisieStock { SaisieStock(enStock: fiche.quantite, nombre: nombre) }

    var body: some View {
        ScrollViewReader { defilement in
            feuille
                .task(id: saisie.tropGrand) { await direLaLimite(par: defilement) }
                // Tapé pendant que le clavier monte : la feuille avait défilé avant qu'il ne couvre la phrase.
                .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidShowNotification)) { _ in
                    montrerLaLimite(par: defilement)
                }
        }
        .disabled(envoi)
        .feuilleACrans()
        .onAppear { actif = true }
    }

    private var feuille: some View {
        FeuilleDeSaisie(titre: fiche.repere, erreur: erreur) {
            Section {
                LabeledContent(fiche.libelle) {
                    Text(TextesStock.enStock(fiche.quantite)).accessibilityIdentifier("materiel.stock.reste")
                }
            }
            Section {
                ChampNombre(titre: TextesStock.combien, nombre: $nombre, identifiant: "materiel.stock.nombre")
                    .focused($actif)
                // Une rangée, pas un pied de section : un formulaire ne sait défiler que jusqu'à une rangée.
                if saisie.tropGrand {
                    Text(TextesStock.limite(saisie.max))
                        .font(.footnote)
                        .foregroundStyle(palette.danger)
                        .accessibilityIdentifier(Self.limite)
                        .id(Self.limite)
                }
            }
        } barre: {
            BoutonsFeuille(
                envoi: envoi, libelle: TextesStock.ajouter, actif: saisie.ajout != nil,
                identifiant: "materiel.stock.ajouter", envoyer: envoyer)
        }
    }

    /// La limite se voit et se lit : au très grand texte, le clavier la couvrait, et il ne restait qu'un bouton
    /// gris. L'attente laisse la phrase entrer dans le formulaire ; une correction dans la foulée l'annule.
    private func direLaLimite(par defilement: ScrollViewProxy) async {
        guard saisie.tropGrand, (try? await Task.sleep(for: .milliseconds(100))) != nil else { return }
        montrerLaLimite(par: defilement)
        AccessibilityNotification.Announcement(TextesStock.limite(saisie.max)).post()
    }

    /// Le défilement le plus court : rien ne bouge quand la phrase est déjà à l'écran.
    private func montrerLaLimite(par defilement: ScrollViewProxy) {
        guard saisie.tropGrand else { return }
        withAnimation(mouvementReduit ? nil : .snappy) { defilement.scrollTo(Self.limite) }
    }

    private func envoyer() async {
        guard let ajout = saisie.ajout else { return }
        envoi = true
        defer { envoi = false }
        do {
            porte.avis.direApresFermeture(
                try await etat.soumettre(.reapprovisionner(objet: objet.id, nombre: ajout), par: porte))
            fermer()
        } catch {
            withAnimation(.snappy) { erreur = ErreurService.depuis(error).phrase }
        }
    }
}
