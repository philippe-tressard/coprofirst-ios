// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// L'en-tête du conseil : l'AG qui l'a élu, la communauté WhatsApp — et le président,
/// choisi parmi les membres : un seul, par construction (`surPresident` du site).
struct FeuilleEnteteConseil: View {
    let conseil: ConseilCS
    let enregistrer: (ConseilCS) async throws -> Void
    @State private var annee = ""
    @State private var aUneDate = false
    @State private var date = Date.now
    @State private var whatsapp = ""
    @State private var president: Int?

    var body: some View {
        FeuilleAnnuaire(titre: TextesAnnuaire.conseil, identifiant: "cs.feuille.entete-conseil", envoyer: envoyer) {
            Section(TextesAnnuaireCS.voteEnAG) {
                TextField(TextesAnnuaireCS.anneeIndication, text: $annee)
                    .keyboardType(.numberPad)
                    .accessibilityLabel(TextesAnnuaireCS.voteEnAG)
                Toggle(TextesAnnuaireCS.dateAG, isOn: $aUneDate.animation(.snappy))
                if aUneDate {
                    DatePicker(TextesAnnuaireCS.dateAG, selection: $date, displayedComponents: .date)
                        .environment(\.timeZone, FormatsDuSite.paris)
                }
            }
            Section(TextesAnnuaireCS.whatsapp) {
                TextField(TextesAnnuaireCS.whatsappIndication, text: $whatsapp)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
            if !conseil.membres.isEmpty {
                Section(TextesAnnuaire.president) {
                    Picker(TextesAnnuaire.president, selection: $president) {
                        Text(TextesAnnuaireCS.aucun).tag(Int?.none)
                        ForEach(Array(conseil.membres.enumerated()), id: \.offset) { rang, membre in
                            Text(membre.nomAffiche).tag(Int?.some(rang))
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                }
            }
        }
        .onAppear {
            annee = conseil.agAnnee.map(String.init) ?? ""
            if let lue = FormatsDuSite.lire(conseil.agDate) {
                aUneDate = true
                date = lue
            }
            whatsapp = conseil.whatsappUrl ?? ""
            president = conseil.membres.firstIndex { $0.estPresident == true }
        }
    }

    private func envoyer() async throws {
        var nouveau = conseil.avecPresident(president)
        nouveau.agAnnee = Int(annee.trimmingCharacters(in: .whitespaces))
        nouveau.agDate = aUneDate ? FormatsDuSite.jourISO(date) : nil
        nouveau.whatsappUrl = whatsapp.nulSiVide
        try await enregistrer(nouveau)
    }
}

/// Un membre du conseil : sa civilité, son prénom, son nom — et, dès la frappe, l'inscrit (par le
/// prénom et le nom, #907) et le logement (par le nom) que le SERVEUR y rapproche (#55), comme le site.
struct FeuilleMembreConseil: View {
    @State var fiche: SaisieDeFiche<MembreConseil>
    let annoncer: (MembreConseil) -> Void

    var body: some View {
        FeuilleDeFiche(
            fiche: fiche, neuve: TextesAnnuaireCS.nouveauMembreCS, identifiant: "cs.feuille.membre-conseil",
            annoncer: annoncer
        ) { EmptyView() }
    }
}

/// L'en-tête du syndic : son nom (désactivé quand le contrat de syndic fait foi), son
/// adresse, son espace client — et l'interlocuteur principal, un seul.
struct FeuilleEnteteSyndic: View {
    @State var syndic: SyndicCS
    let enregistrer: (SyndicCS) async throws -> Void
    @State private var principal: Int?

    var body: some View {
        FeuilleAnnuaire(titre: TextesAnnuaire.syndic, identifiant: "cs.feuille.entete-syndic", envoyer: envoyer) {
            Section {
                TextField(TextesAnnuaireCS.nomSyndicIndication, text: champ(\.nomSyndic))
                    .disabled(!syndic.nomSaisissable)
                    .accessibilityLabel(TextesAnnuaireCS.nomSyndic)
            } header: {
                Text(TextesAnnuaireCS.nomSyndic)
            } footer: {
                Text(
                    syndic.nomDuContrat
                        ? TextesAnnuaireCS.nomDuContrat
                        : syndic.nomSaisissable ? TextesAnnuaireCS.nomSaisi : TextesAnnuaireCS.nomSourceInconnue)
            }
            Section(TextesAnnuaireCS.adresse) {
                TextField(TextesAnnuaireCS.adresseIndication, text: champ(\.adresse), axis: .vertical)
                    .lineLimit(2...4)
            }
            Section(TextesAnnuaireCS.siteWeb) {
                TextField("https://…", text: champ(\.siteWeb))
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
            if !syndic.membres.isEmpty {
                Section(TextesAnnuaire.principal) {
                    Picker(TextesAnnuaire.principal, selection: $principal) {
                        Text(TextesAnnuaireCS.aucun).tag(Int?.none)
                        ForEach(Array(syndic.membres.enumerated()), id: \.offset) { rang, membre in
                            Text(membre.nomAffiche).tag(Int?.some(rang))
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                }
            }
        }
        .onAppear { principal = syndic.membres.firstIndex { $0.estPrincipal == true } }
    }

    private func champ(_ chemin: WritableKeyPath<SyndicCS, String?>) -> Binding<String> {
        Binding { syndic[keyPath: chemin] ?? "" } set: { syndic[keyPath: chemin] = $0 }
    }

    private func envoyer() async throws {
        try await enregistrer(syndic.avecPrincipal(principal))
    }
}

/// Un interlocuteur du syndic : civilité, prénom, nom, fonction, courriel et numéros —
/// un champ par numéro. Il se lie à un inscrit, sans logement.
struct FeuilleMembreSyndic: View {
    @State var fiche: SaisieDeFiche<MembreSyndic>
    let annoncer: (MembreSyndic) -> Void
    @State private var telephones: [AnnuaireCS.ChampTelephone] = []

    var body: some View {
        FeuilleDeFiche(
            fiche: fiche, neuve: TextesAnnuaireCS.nouveauMembreSyndic, identifiant: "cs.feuille.membre-syndic",
            annoncer: annoncer
        ) {
            Section {
                TextField(TextesAnnuaireCS.fonctionIndication, text: champ(\.fonction))
                    .accessibilityLabel(TextesAnnuaireCS.fonction)
                TextField(TextesAnnuaireCS.email, text: champ(\.email))
                    .keyboardType(.emailAddress)
                    .textContentType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
            Section(TextesAnnuaireCS.telephones(telephones.count)) {
                ForEach($telephones) { $champ in
                    TextField(TextesAnnuaireCS.telephoneIndication, text: $champ.numero)
                        .keyboardType(.phonePad)
                        .textContentType(.telephoneNumber)
                }
                .onDelete { telephones.remove(atOffsets: $0) }
                Button { telephones.append(.init(numero: "")) } label: {
                    Label(TextesAnnuaireCS.ajouterTelephone, systemImage: "plus")
                }
            }
        }
        .onAppear { telephones = AnnuaireCS.champsTelephone(fiche.membre.telephones).map { .init(numero: $0) } }
        .onChange(of: telephones) { fiche.membre.telephone = AnnuaireCS.champTelephone(telephones.map(\.numero)) }
    }

    private func champ(_ chemin: WritableKeyPath<MembreSyndic, String?>) -> Binding<String> {
        Binding { fiche.membre[keyPath: chemin] ?? "" } set: { fiche.membre[keyPath: chemin] = $0 }
    }
}

/// La feuille d'une fiche, du conseil ou du syndic : l'identité, l'inscrit rapproché, puis ses champs propres — et la
/// question d'un lien resté sur l'inscrit d'avant (#924). Elle se ferme une fois la fiche enregistrée, et annoncée.
private struct FeuilleDeFiche<Membre: FicheAnnuaire, Champs: View>: View {
    @Bindable var fiche: SaisieDeFiche<Membre>
    let neuve: String
    let identifiant: String
    let annoncer: (Membre) -> Void
    @ViewBuilder let champs: () -> Champs
    @Environment(\.dismiss) private var fermer

    var body: some View {
        FeuilleDeSaisie(
            titre: fiche.membre.id == nil ? neuve : TextesAnnuaireCS.ficheMembre, erreur: fiche.erreur,
            avertissement: fiche.avertissement
        ) {
            ChampsIdentite(
                genre: $fiche.membre.genre, prenom: $fiche.membre.prenom, nom: $fiche.membre.nom,
                nomServi: fiche.membre.nomServi)
            RapprochementServi(fiche: fiche)
            champs()
        } barre: {
            BoutonsFeuille(envoi: fiche.envoi, actif: fiche.complete, identifiant: identifiant) {
                if await fiche.enregistrer() { finir() }
            }
        }
        .disabled(fiche.envoi)
        .interactiveDismissDisabled(fiche.envoi)
        .modifier(RapprochementDeLaSaisie(fiche: fiche))
        .alert(
            TextesAnnuaireCS.lieeAUnAutre,
            isPresented: Binding { fiche.demande != nil } set: { if !$0 { fiche.demande = nil } },
            presenting: fiche.demande
        ) { demande in
            Button(TextesAnnuaireCS.garderLeLien) {
                Task { if await fiche.garderLeLien(demande) { finir() } }
            }
            Button(TextesAnnuaireCS.revenirALaFiche, role: .cancel) { fiche.revenirALaFiche(demande) }
        } message: { demande in
            Text(TextesAnnuaireCS.lienARevoir(demande.fiche, demande.inscrit))
        }
    }

    private func finir() {
        annoncer(fiche.membre)
        fermer()
    }
}

/// Civilité, prénom et nom : les trois champs de toute fiche — puis le nom affiché que
/// le serveur en rend (#135).
private struct ChampsIdentite: View {
    @Binding var genre: String?
    @Binding var prenom: String?
    @Binding var nom: String?
    /// Le nom servi avec la fiche : il nomme la fiche telle qu'enregistrée, sans redemande.
    let connu: (NomSaisi, String)?

    init(genre: Binding<String?>, prenom: Binding<String?>, nom: Binding<String?>, nomServi: String?) {
        _genre = genre
        _prenom = prenom
        _nom = nom
        connu = nomServi.map { (NomSaisi(prenom: prenom.wrappedValue ?? "", nom: nom.wrappedValue ?? ""), $0) }
    }

    var body: some View {
        Section {
            let civilite = Binding { genre ?? AnnuaireCS.civiliteParDefaut } set: { genre = $0 }
            Picker(TextesAnnuaireCS.civilite, selection: civilite) {
                ForEach(TablesEspaceCS.civilites, id: \.self) { Text($0).tag($0) }
            }
            .pickerStyle(.segmented)
            TextField(TextesAnnuaireCS.prenom, text: Binding { prenom ?? "" } set: { prenom = $0 })
                .textContentType(.givenName)
                .accessibilityIdentifier("cs.feuille.prenom")
            TextField(TextesAnnuaireCS.nom, text: Binding { nom ?? "" } set: { nom = $0 })
                .textContentType(.familyName)
                .accessibilityIdentifier("cs.feuille.nom")
            NomDeLaSaisie(
                saisie: NomSaisi(prenom: prenom ?? "", nom: nom ?? ""), connu: connu,
                identifiant: "cs.feuille.nom-affiche")
        }
    }
}

/// La feuille d'un en-tête de l'annuaire : son formulaire, « Annuler » et « Enregistrer », et la
/// phrase du serveur si l'enregistrement est refusé.
private struct FeuilleAnnuaire<Champs: View>: View {
    let titre: String
    let identifiant: String
    let envoyer: () async throws -> Void
    @ViewBuilder let champs: () -> Champs
    @State private var envoi = false
    @State private var erreur: String?
    @Environment(\.dismiss) private var fermer

    var body: some View {
        FeuilleDeSaisie(titre: titre, erreur: erreur) {
            champs()
        } barre: {
            BoutonsFeuille(envoi: envoi, identifiant: identifiant) {
                envoi = true
                defer { envoi = false }
                do {
                    try await envoyer()
                    fermer()
                } catch {
                    withAnimation(.snappy) { erreur = ErreurService.depuis(error).phrase }
                }
            }
        }
        .disabled(envoi)
    }
}
