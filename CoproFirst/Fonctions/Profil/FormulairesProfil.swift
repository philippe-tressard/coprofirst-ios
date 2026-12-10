// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// « Informations personnelles » : prénom, nom, adresse, téléphone, société, fonction.
/// Une nouvelle adresse demande le mot de passe actuel et ne vaut qu'une fois confirmée.
struct FormulaireIdentite: View {
    let compte: Compte
    let installation: Installation
    let enregistre: (String) -> Void
    @Environment(Parcours.self) private var parcours
    @Environment(\.dismiss) private var fermer
    @Environment(\.palette) private var palette
    @State private var saisie = SaisieIdentite()
    @State private var envoi = false
    @State private var erreur: ErreurService?

    var body: some View {
        Form {
            Section {
                if let erreur {
                    MessageErreur(texte: erreur.phrase).listRowBackground(Color.clear).listRowInsets(.init())
                }
            } header: {
                EnTeteDeFormulaire(titre: FormulaireIdentite.titre, identifiant: "profil.identite.titre")
            }
            Section {
                TextField("Prénom", text: $saisie.prenom).textContentType(.givenName)
                    .accessibilityIdentifier("profil.identite.prenom")
                TextField("Nom", text: $saisie.nom).textContentType(.familyName)
                    .accessibilityIdentifier("profil.identite.nom")
                NomDeLaSaisie(
                    saisie: NomSaisi(prenom: saisie.prenom, nom: saisie.nom),
                    connu: (NomSaisi(prenom: compte.prenom, nom: compte.nom), compte.nomAffiche),
                    identifiant: "profil.identite.nom-affiche")
            }
            Section {
                TextField("Adresse e-mail", text: $saisie.email)
                    .textContentType(.emailAddress).keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                if saisie.changeAdresse(compte.email) {
                    SecureField("Mot de passe actuel", text: $saisie.motDePasseActuel).textContentType(.password)
                }
            } footer: {
                if saisie.changeAdresse(compte.email) {
                    Text("""
                        Un lien de confirmation partira à la nouvelle adresse et un avis à l’actuelle, \
                        qui reste celle de votre compte — connexion comprise — jusqu’à ce que vous \
                        cliquiez sur le lien.
                        """)
                }
            }
            Section {
                TextField("Téléphone", text: $saisie.telephone, prompt: Text("+33 6 39 98 00 00"))
                    .textContentType(.telephoneNumber).keyboardType(.phonePad)
                TextField("Société", text: $saisie.societe, prompt: Text("Ex : Agence Dupont, Cabinet ABC…"))
                    .textContentType(.organizationName)
                TextField("Fonction", text: $saisie.fonction, prompt: Text("Ex : Gestionnaire, Mandataire…"))
                    .textContentType(.jobTitle)
            }
        }
        .scrollContentBackground(.hidden)
        .background(palette.bg)
        .animation(.snappy, value: saisie.changeAdresse(compte.email))
        // Entre « Annuler » et « Enregistrer », la barre le tronquait en « Informations… » (#411).
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .interactiveDismissDisabled(envoi)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Annuler") { fermer() } }
            ToolbarItem(placement: .confirmationAction) {
                if envoi {
                    ProgressView()
                } else {
                    Button("Enregistrer") { Task { await enregistrer() } }
                        .fontWeight(.semibold)
                        .disabled(!saisie.complete(compte.email))
                }
            }
        }
        .onAppear { if saisie.email.isEmpty { saisie = SaisieIdentite(compte) } }
    }

    static var titre: String { Langue.texte("Informations personnelles") }

    private func enregistrer() async {
        envoi = true
        defer { envoi = false }
        do {
            let service = parcours.serviceProfil
            let lien = try await service.modifierIdentite(saisie, ancienne: compte.email, dans: installation)
            fermer()
            enregistre(
                lien
                    ? Langue.texte("""
                        Un lien de confirmation a été envoyé à \(saisie.email). Votre adresse actuelle \
                        reste celle du compte jusqu’à ce que vous cliquiez dessus.
                        """)
                    : Langue.texte("Profil mis à jour"))
        } catch {
            withAnimation(.snappy) { erreur = ErreurService.depuis(error) }
        }
    }
}

/// « Modifier le mot de passe » : l'actuel, puis le nouveau saisi deux fois. Le bouton
/// dit pourquoi il attend, dans l'ordre du site. `temporaire` : la porte d'un compte au
/// mot de passe temporaire (#377) — l'enregistrement relit le compte, qui rouvre l'app.
struct MotDePasseView: View {
    let installation: Installation
    var temporaire = false
    @Environment(Parcours.self) private var parcours
    @Environment(\.dismiss) private var fermer
    @Environment(\.palette) private var palette
    @State private var actuel = ""
    @State private var nouveau = ""
    @State private var confirmation = ""
    @State private var envoi = false
    /// Un refus (actuel incorrect, nouveau trop faible) porte la phrase du serveur.
    @State private var erreur: ErreurService?
    @State private var reussi = false
    /// Chaque changement réussi : le retour haptique, aussi sur la porte, qui n'a pas d'alerte (#405).
    @State private var succes = 0

    var body: some View {
        Form {
            Section {
                SecureField(temporaire ? "Mot de passe temporaire" : "Mot de passe actuel", text: $actuel)
                    .textContentType(.password)
                    .accessibilityIdentifier("motDePasse.actuel")
            } header: {
                if temporaire {
                    EnTeteDeFormulaire(titre: MotDePasseView.titreTemporaire, identifiant: "motDePasse.titre")
                }
            } footer: {
                Text(
                    temporaire
                        ? Langue.texte(
                            """
                            Votre mot de passe est temporaire : saisissez-le, puis choisissez-en un nouveau pour \
                            continuer.
                            """)
                        : Langue.texte("Il vous faut votre mot de passe actuel, puis le nouveau saisi deux fois."))
            }
            Section {
                SecureField("Nouveau mot de passe", text: $nouveau).textContentType(.newPassword)
                    .accessibilityIdentifier("motDePasse.nouveau")
                SecureField("Confirmation", text: $confirmation).textContentType(.newPassword)
                    .accessibilityIdentifier("motDePasse.confirmation")
            } footer: {
                if !confirmation.isEmpty, confirmation != nouveau {
                    Text("Cette saisie diffère du nouveau mot de passe.").foregroundStyle(palette.danger)
                } else if let attente {
                    Text(attente)
                }
            }
            if let message = erreur?.phrase {
                MessageErreur(texte: message).listRowBackground(Color.clear).listRowInsets(.init())
            }
            Section {
                Button {
                    Task { await modifier() }
                } label: {
                    Text(
                        envoi
                            ? Langue.texte("Modification…")
                            : temporaire
                                ? Langue.texte("Choisir ce mot de passe") : Langue.texte("Modifier le mot de passe")
                    )
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plein)
                .accessibilityIdentifier("motDePasse.valider")
                .disabled(attente != nil || envoi)
                .listRowBackground(Color.clear)
                .listRowInsets(.init())
            }
        }
        .scrollContentBackground(.hidden)
        .background(palette.bg)
        // La porte n'a pas de titre dans la barre : « Se déconnecter » ne lui laissait que
        // « Choisir votre mot de… » (#411). Son titre est l'en-tête du formulaire.
        .navigationTitle(temporaire ? "" : "Mot de passe")
        .navigationBarTitleDisplayMode(temporaire ? .inline : .automatic)
        .sensoryFeedback(.success, trigger: succes)
        .alert("Mot de passe modifié", isPresented: $reussi) { Button("OK") { fermer() } }
    }

    static var titreTemporaire: String { Langue.texte("Choisir votre mot de passe") }

    /// Ce qui manque encore, ou rien quand le bouton peut s'ouvrir.
    private var attente: String? {
        if actuel.isEmpty {
            return temporaire
                ? Langue.texte("Saisissez d’abord votre mot de passe temporaire.")
                : Langue.texte("Saisissez d’abord votre mot de passe actuel.")
        }
        if nouveau.count < TablesProfil.longueurMinimaleMotDePasse {
            let minimum = TablesProfil.longueurMinimaleMotDePasse
            return Langue.texte("Le nouveau mot de passe doit faire \(minimum) caractères au minimum.")
        }
        if nouveau != confirmation {
            return Langue.texte("Les deux saisies du nouveau mot de passe doivent être identiques.")
        }
        return nil
    }

    private func modifier() async {
        envoi = true
        defer { envoi = false }
        do {
            try await parcours.serviceProfil.changerMotDePasse(actuel: actuel, nouveau: nouveau, dans: installation)
            erreur = nil
            succes += 1
            // Temporaire : le compte relu ne porte plus le drapeau, l'app s'ouvre (`RacineView`).
            // Le jeton d'accès est tombé avec l'ancien mot de passe : la relecture le renouvelle.
            guard temporaire else { reussi = true; return }
            await parcours.rafraichirProfil()
            if parcours.ouverteAJour?.profil?.motDePasseAChanger == true {
                // Changé, mais le compte n'a pas pu être relu : ne pas resaisir l'ancien.
                withAnimation(.snappy) { erreur = .refus(.init(phrase: MotDePasseTemporaireView.nonRelu)) }
            }
        } catch {
            withAnimation(.snappy) { erreur = ErreurService.depuis(error) }
        }
    }
}

/// Le titre d'un formulaire du Profil que la barre tronquerait entre ses boutons (#411) :
/// dans le contenu, comme le site, en tête de la première section — il passe à la ligne
/// à toute taille, et VoiceOver le lit comme un en-tête. La barre n'a alors pas de titre.
struct EnTeteDeFormulaire: View {
    let titre: String
    let identifiant: String
    @Environment(\.palette) private var palette

    var body: some View {
        Text(titre)
            .font(.titre(.largeTitle))
            .foregroundStyle(palette.text)
            .textCase(nil)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.bottom, 8)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier(identifiant)
    }
}
