// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// La fiche d'un compte : ce que le serveur en sert, puis les gestes que l'app porte —
/// chacun offert aux seuls rôles que sa route accepte : la communauté et la suppression
/// à l'administration (`require_admin`), l'auto-match au conseil et à l'administration
/// (`require_cs_or_admin`), pour un compte actif sans lot, comme le site ; les rôles,
/// tels que le serveur les sert (`gestes_roles`, #89), et le nouveau nom à confirmer à
/// l'administration (#859).
struct FicheUtilisateurAdmin: View {
    let id: Int
    let etat: EtatUtilisateursAdmin
    let service: any ServiceUtilisateursAdmin
    let contexte: ContexteOnglet
    @State private var aSupprimer = false
    @State private var roleAConfirmer: GesteDeRole?
    @State private var roleSousPreuve: GesteDeRole?
    /// L'annonce d'un rôle donné, dite une fois sa feuille puis la fiche fermées.
    @State private var roleDonne: PhraseAvis?
    @State private var echec: String?
    @Environment(\.dismiss) private var fermer
    @Environment(\.palette) private var palette
    @Environment(Parcours.self) private var parcours

    var body: some View {
        NavigationStack {
            Group {
                if let compte = etat.compte(id) {
                    questionsDuRole(fiche(compte), compte)
                } else {
                    ContentUnavailableView(TextesUtilisateursAdmin.aucunResultat, systemImage: "person.slash")
                }
            }
            .scrollContentBackground(.hidden)
            .background(palette.bg)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(TextesUtilisateursAdmin.fermer) { fermer() }
                        .accessibilityIdentifier("admin.fiche.fermer")
                }
            }
        }
    }

    private func fiche(_ compte: UtilisateurAdmin) -> some View {
        let nom = compte.nomAffiche
        return Form {
            if let echec {
                Section { MessageErreur(texte: echec).listRowInsets(EdgeInsets()) }
            }
            identite(compte)
            if compte.ancienNom != nil && contexte.droits.administrateur { confirmationDuNom(compte) }
            Section(TextesUtilisateursAdmin.etiquettes) {
                ForEach(TextesUtilisateursAdmin.etiquettesCompte, id: \.cle) { etiquette in
                    let valeur = compte.etiquettes[etiquette.cle] ?? "manque"
                    LabeledContent(etiquette.libelle) {
                        Text(etiquette.texte(valeur))
                            .multilineTextAlignment(.trailing)
                            .foregroundStyle(valeur == "manque" ? palette.danger : palette.textMuted)
                    }
                }
            }
            gestes(compte, nom)
            Section {
                RenvoiAuSite(
                    texte: TextesUtilisateursAdmin.surLeSiteSansRoles,
                    onglet: "utilisateurs",
                    adresse: contexte.installation.adresse)
            }
        }
        .disabled(etat.enCours == compte.id)
        .navigationTitle(nom)
        .confirmationDialog(
            TextesUtilisateursAdmin.confirmerSuppression(nom, compte.email), isPresented: $aSupprimer,
            titleVisibility: .visible
        ) {
            Button(TextesUtilisateursAdmin.supprimer, role: .destructive) {
                geste { PhraseAvis(texte: try await etat.supprimer(compte, service, contexte.installation)) }
            }
        }
    }

    /// Donner ou retirer un rôle : la confirmation, ou la feuille d'un rôle « sous preuve ».
    private func questionsDuRole(_ contenu: some View, _ compte: UtilisateurAdmin) -> some View {
        contenu
            .confirmationDialog(
                roleAConfirmer.map { confirmation($0, compte).question } ?? "",
                isPresented: Binding { roleAConfirmer != nil } set: { if !$0 { roleAConfirmer = nil } },
                titleVisibility: .visible, presenting: roleAConfirmer
            ) { offert in
                Button(TextesUtilisateursAdmin.confirmer, role: offert.geste == .retirer ? .destructive : nil) {
                    geste {
                        let annonce = try await etat.changerRole(compte, offert, service, contexte.installation)
                        // Un rôle qu'on se retire à soi-même vaut aussitôt : le profil se relit.
                        await parcours.rafraichirProfil()
                        return PhraseAvis(texte: annonce)
                    }
                }
            } message: { offert in
                if let suite = confirmation(offert, compte).suite { Text(suite) }
            }
            .sheet(item: $roleSousPreuve, onDismiss: annoncerLeRole) { offert in
                RoleSousPreuveFeuille(
                    confirmation: confirmation(offert, compte), installation: contexte.installation
                ) { motDePasse in
                    await donner(offert, a: compte, motDePasse: motDePasse)
                }
                .feuilleACrans()
            }
    }

    private func confirmationDuNom(_ compte: UtilisateurAdmin) -> some View {
        Section {
            Button {
                geste { PhraseAvis(texte: try await etat.confirmerNom(compte, service, contexte.installation)) }
            } label: {
                Label(TextesUtilisateursAdmin.confirmerNouveauNom, systemImage: "checkmark.circle")
            }
            .gesteEnLigne()
            .accessibilityIdentifier("admin.fiche.confirmer-nom")
        }
    }

    /// `nil` : le rôle est donné ; sinon la phrase du serveur, à montrer dans la feuille.
    private func donner(_ offert: GesteDeRole, a compte: UtilisateurAdmin, motDePasse: String) async -> String? {
        do {
            let annonce = try await etat.changerRole(
                compte, offert, service, contexte.installation, motDePasse: motDePasse)
            await parcours.rafraichirProfil()
            roleDonne = PhraseAvis(texte: annonce)
            // « Annuler » pendant l'envoi : la feuille est déjà partie, plus rien ne l'annoncera.
            if roleSousPreuve == nil { annoncerLeRole() }
            return nil
        } catch {
            return ErreurService.depuis(error).phrase
        }
    }

    private func annoncerLeRole() {
        guard let roleDonne else { return }
        contexte.avis.direApresFermeture(roleDonne)
        fermer()
    }

    /// La question et sa suite (`ConfirmationRole`) : « votre compte » quand la fiche est
    /// celle du lecteur — l'identifiant gardé avec son profil (#94).
    private func confirmation(_ offert: GesteDeRole, _ compte: UtilisateurAdmin) -> ConfirmationRole {
        let lecteur = (parcours.ouverteAJour?.profil ?? contexte.installation.profil)?.idCompte
        return ConfirmationRole(offert, sur: compte, lecteur: lecteur)
    }

    private func identite(_ compte: UtilisateurAdmin) -> some View {
        Section(TextesUtilisateursAdmin.identite) {
            PastillesCompte(compte: compte).padding(.vertical, 4)
            if let ancien = compte.ancienNom {
                Text(TextesUtilisateursAdmin.aChangeDeNom(ancien)).foregroundStyle(palette.textMuted)
            }
            ligne(TextesUtilisateursAdmin.email, compte.email)
            ligne(TextesUtilisateursAdmin.statut, RolesUtilisateur.libelleStatut(compte.statut))
            ligne(TextesUtilisateursAdmin.batiment, compte.batimentNom ?? "—")
            if let bailleur = compte.nomProprietaire, compte.statut == "locataire" {
                Text(TextesUtilisateursAdmin.bailleur(bailleur)).foregroundStyle(palette.textMuted)
            }
            ligne(TextesUtilisateursAdmin.inscription, FormatsDuSite.date(compte.creeLe))
            ligne(TextesUtilisateursAdmin.derniereConnexion, FormatsDuSite.dateHeure(compte.derniereConnexion))
            if let averti = compte.purgeAvertieLe {
                VStack(alignment: .leading, spacing: 4) {
                    Label(TextesUtilisateursAdmin.purgeAvertie(FormatsDuSite.date(averti)), systemImage: "clock")
                        .foregroundStyle(palette.warningTexte)
                    Text(TextesUtilisateursAdmin.purgeAide).font(.footnote).foregroundStyle(palette.textMuted)
                }
            }
        }
    }

    @ViewBuilder
    private func gestes(_ compte: UtilisateurAdmin, _ nom: String) -> some View {
        let droits = contexte.droits
        Section(TextesUtilisateursAdmin.communaute) {
            ligne(TextesUtilisateursAdmin.communaute, etatCommunaute(compte.ban))
            if droits.administrateur {
                let banni = compte.ban.banni
                Button {
                    geste {
                        PhraseAvis(texte: try await etat.basculerCommunaute(compte, service, contexte.installation))
                    }
                } label: {
                    Label(
                        banni ? TextesUtilisateursAdmin.autoriser : TextesUtilisateursAdmin.interdire,
                        systemImage: banni ? "checkmark.circle" : "lock")
                }
                .tint(banni ? palette.successTexte : palette.warningTexte)
                .accessibilityIdentifier("admin.fiche.communaute")
            }
        }
        let parExploitant = compte.operateurDesigneParLExploitant(
            instanceCommune: contexte.installation.operateurParExploitant == true)
        let roles = compte.gestesRoles
        if !roles.isEmpty || !compte.gestesInconnus.isEmpty || parExploitant {
            GestesRolesCompte(gestes: roles, inconnus: compte.gestesInconnus, parExploitant: parExploitant) {
                if compte.demandeMotDePasse($0) { roleSousPreuve = $0 } else { roleAConfirmer = $0 }
            }
        }
        if (droits.cs || droits.administrateur) && compte.actif && !compte.aDesLots {
            Section {
                Button {
                    geste { try await etat.relancerRapprochement(compte, service, contexte.installation) }
                } label: {
                    Label(TextesUtilisateursAdmin.rapprochement, systemImage: "arrow.triangle.2.circlepath")
                }
                .accessibilityIdentifier("admin.fiche.rapprochement")
            }
        }
        if droits.administrateur {
            Section {
                Button(role: .destructive) { aSupprimer = true } label: {
                    Label(TextesUtilisateursAdmin.supprimer, systemImage: "trash")
                }
                .accessibilityIdentifier("admin.fiche.supprimer")
            }
        }
    }

    private func etatCommunaute(_ ban: BanCommunaute) -> String {
        if ban.interdit { return TextesUtilisateursAdmin.banniPourDeBon }
        if ban.banni, let fin = ban.jusquAu { return TextesUtilisateursAdmin.banniJusquAu(FormatsDuSite.date(fin)) }
        return TextesUtilisateursAdmin.autorisee
    }

    private func ligne(_ libelle: String, _ valeur: String) -> some View {
        LabeledContent(libelle) {
            Text(valeur).multilineTextAlignment(.trailing).foregroundStyle(palette.textMuted).textSelection(.enabled)
        }
    }

    /// Un geste : réussi, la fiche se ferme et son annonce suit la fermeture (dite avant,
    /// elle passerait derrière la feuille, #43) ; refusé, la phrase du serveur reste ici.
    private func geste(_ faire: @escaping () async throws -> PhraseAvis) {
        Task {
            do {
                contexte.avis.direApresFermeture(try await faire())
                fermer()
            } catch {
                withAnimation(.snappy) { echec = ErreurService.depuis(error).phrase }
            }
        }
    }
}
