// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Écran 3 — un seul écran : la résidence, puis les identifiants. La palette de la
/// résidence s'applique dès qu'elle est reconnue.
struct ConnexionView: View {
    let preremplissage: Parcours.Preremplissage
    @Environment(Parcours.self) private var parcours
    @Environment(Reseau.self) private var reseau
    @Environment(\.palette) private var palette
    @State private var saisieResidence = ""
    @State private var decouverte = EtatDecouverte()
    @State private var email = ""
    @State private var motDePasse = ""
    @State private var voirMotDePasse = false
    @State private var enCours = false
    @State private var erreur: ErreurService?
    @State private var reussite = 0
    @State private var scanner = false
    /// L'adresse lue dans un QR ou venue d'un lien (#18), et d'où : elle se confirme
    /// toujours avant le mot de passe (#82). Une autre adresse retombe sur la saisie.
    @State private var adresseAConfirmer: (adresse: URL, origine: OrigineAdresse)?
    /// L'hôte confirmé pour la passkey : la page ne s'ouvre qu'une fois la feuille partie (#804).
    @State private var passkeyConfirmee = false
    @State private var reprisePasskey = 0
    @FocusState private var champ: Champ?
    #if DEBUG
    @State private var trace = TraceDuFocus()
    #endif

    private enum Champ { case email, motDePasse }

    /// L'ancre du bouton « Se connecter », pour le garder au-dessus du clavier (#47).
    private static let ancreValider = "connexion.valider"

    var body: some View {
        ScrollViewReader { defilement in
            formulaire
                .onChange(of: champ) { _, nouveau in
                    if nouveau == .motDePasse { montrerValider(defilement) }
                }
                // Chaque changement de cadre du clavier, pas sa seule apparition : le clavier du
                // mot de passe peut changer de hauteur après le passage du focus. En CI (iOS 26.5),
                // le bouton est resté non défilé (540 au lieu de 513) et le toucher n'a rien fait (#183).
                .onReceive(
                    NotificationCenter.default.publisher(for: UIResponder.keyboardDidChangeFrameNotification)
                ) { _ in
                    if champ == .motDePasse { montrerValider(defilement) }
                }
        }
    }

    private var formulaire: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Connectez-vous à votre espace")
                    .font(.titre(.title))
                    .foregroundStyle(palette.text)
                    .accessibilityAddTraits(.isHeader)
                ChampResidence(
                    saisie: $saisieResidence, reconnue: parcours.reconnue, enCours: decouverte.enCours,
                    erreur: decouverte.erreur, scanner: { scanner = true })
                // En lecture seule, on se connecte encore pour lire (R6, #262) : on le sait avant.
                BandeauInstallation(encartPour: parcours.reconnue)
                if let aide = preremplissage.aide { AideDemo(texte: aide) }
                if let avis = parcours.avis {
                    Label(avis, systemImage: "info.circle.fill")
                        .font(.subheadline)
                        .foregroundStyle(palette.text)
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(palette.neutreFond, in: .rect(cornerRadius: Mise.rayon, style: .continuous))
                }
                ChampSaisie(
                    libelle: Langue.texte("Adresse électronique"),
                    champ: {
                        TextField("vous@example.com", text: $email)
                            .keyboardType(.emailAddress)
                            .textContentType(.username)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .submitLabel(.next)
                            .focused($champ, equals: .email)
                            .onSubmit {
                                #if DEBUG
                                trace.suivreRetour { champTrace }
                                #endif
                                champ = .motDePasse
                            }
                            .accessibilityIdentifier("connexion.email")
                    }, enErreur: erreur == .identifiantsRefuses)
                ChampSaisie(
                    libelle: Langue.texte("Mot de passe"), champ: { champMotDePasse },
                    enErreur: erreur == .identifiantsRefuses)
                Button("Mot de passe oublié ?") { parcours.ouvrirSurLeSite(CheminDuSite.motDePasseOublie) }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(palette.primary)
                    .frame(maxWidth: .infinity, minHeight: Mise.cible, alignment: .trailing)
                    .disabled(parcours.reconnue == nil)
                if let erreur { MessageErreur(texte: erreur.phrase) }
                Button {
                    Task { await seConnecter() }
                } label: {
                    HStack(spacing: 8) {
                        if enCours { ProgressView().tint(palette.surPlein) }
                        Text("Se connecter")
                    }
                }
                .buttonStyle(.plein)
                .disabled(parcours.reconnue == nil || email.isEmpty || motDePasse.isEmpty || enCours)
                .accessibilityIdentifier("connexion.valider")
                .id(Self.ancreValider)
                if let installation = parcours.reconnue { entreeParPasskey(installation) }
                HStack(spacing: 4) {
                    Text("Pas encore de compte ?").foregroundStyle(palette.textMuted)
                    Button("Demander l'accès") { parcours.ouvrirSurLeSite(CheminDuSite.inscription) }
                        .fontWeight(.semibold)
                        .foregroundStyle(palette.primary)
                        .disabled(parcours.reconnue == nil)
                        .accessibilityIdentifier("connexion.demanderAcces")
                }
                .font(.subheadline)
                .frame(maxWidth: .infinity, minHeight: Mise.cible)
            }
            .padding(Mise.marge)
            .largeurDeLecture()
        }
        .scrollDismissesKeyboard(.interactively)
        .fondDePage()
        .voileEnDefilant()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { PastilleOuSuisJe(installation: parcours.reconnue) }
        .sheet(isPresented: $scanner) {
            ScannerQRView { texte in
                scanner = false
                adresseAConfirmer = AdresseInstallation.normaliser(texte).map { ($0, .scan) }
                saisieResidence = texte
            }
            .feuilleACrans()
        }
        .sheet(item: hoteAConfirmer, onDismiss: reprendreLaPasskey) { installation in
            ConfirmationHoteFeuille(installation: installation) {
                switch parcours.garde.geste {
                case .motDePasse: Task { await seConnecter() }
                case .passkey: passkeyConfirmee = true
                }
            }
            .presentationDragIndicator(.visible)
        }
        .sensoryFeedback(.success, trigger: reussite)
        .sensoryFeedback(.success, trigger: parcours.reconnue?.id) { _, nouvelle in nouvelle != nil }
        .sensoryFeedback(.error, trigger: erreur) { _, nouvelle in nouvelle != nil }
        .task(id: saisieResidence) { await reconnaitre() }
        .task(id: parcours.reconnue?.adresse) { await relirePourLaPasskey() }
        .onAppear(perform: preremplir)
        #if DEBUG
        .modifier(SuiviDuFocus(trace: trace, champ: champTrace))
        #endif
    }

    @ViewBuilder
    private var champMotDePasse: some View {
        HStack(spacing: 10) {
            Group {
                if voirMotDePasse {
                    TextField("Votre mot de passe", text: $motDePasse)
                } else {
                    SecureField("Votre mot de passe", text: $motDePasse)
                }
            }
            .textContentType(.password)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .submitLabel(.go)
            .focused($champ, equals: .motDePasse)
            .onSubmit { Task { await seConnecter() } }
            .accessibilityIdentifier("connexion.motDePasse")
            Button {
                voirMotDePasse.toggle()
            } label: {
                Image(systemName: voirMotDePasse ? "eye.slash" : "eye")
                    .foregroundStyle(palette.textMuted)
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: Mise.cible, height: Mise.cible)
            }
            .accessibilityLabel(voirMotDePasse ? "Masquer le mot de passe" : "Afficher le mot de passe")
        }
    }

    /// Le clavier levé couvre le bas du formulaire : sans ceci, « Se connecter » est
    /// SOUS le clavier, et le premier toucher tombe sur le clavier (#47).
    private func montrerValider(_ defilement: ScrollViewProxy) {
        withAnimation(.smooth(duration: 0.3)) { defilement.scrollTo(Self.ancreValider, anchor: .bottom) }
    }

    /// La résidence, puis le courriel de la dernière connexion réussie : il ne reste que
    /// le mot de passe, où le curseur attend — avec la suggestion des mots de passe d'iOS.
    private func preremplir() {
        guard saisieResidence.isEmpty else { return }
        let installation = preremplissage.installation ?? parcours.reconnue
        saisieResidence = installation?.hote ?? preremplissage.adresse.map(AdresseInstallation.enSaisie) ?? ""
        if let adresse = preremplissage.adresse { adresseAConfirmer = (adresse, preremplissage.origine) }
        let retenu = installation.flatMap(parcours.connues.identifiant) ?? ""
        email = preremplissage.email.isEmpty ? retenu : preremplissage.email
        guard installation != nil, !email.isEmpty else { return }
        #if DEBUG
        trace.noter(.prevue, champTrace)
        #endif
        Task {
            // Le champ ne prend le focus qu'une fois l'écran posé (poussé ou racine).
            try? await Task.sleep(for: .milliseconds(450))
            #if DEBUG
            trace.noter(parcours.ouverte == nil ? .affectation : .retenue, champTrace)
            #endif
            // Une résidence ouverte : cet écran n'est plus que celui que l'entrée reconstruit derrière
            // elle après une connexion réussie — il ne prend pas le focus (#787).
            if champ == nil, parcours.ouverte == nil { champ = .motDePasse }
        }
    }

    /// L'adresse reconnue un instant après la frappe (GET /config), sans bouton.
    private func reconnaitre() async {
        guard let adresse = AdresseInstallation.normaliser(saisieResidence) else {
            if parcours.reconnue != nil { withAnimation(.snappy) { parcours.reconnue = nil } }
            return
        }
        if parcours.reconnue?.adresse == adresse {
            // Choisir le mot de passe, c'est refuser Face ID pour cette résidence-ci.
            if !preremplissage.parMotDePasse { await reprendreSiGardee() }
            return
        }
        try? await Task.sleep(for: .milliseconds(600))
        guard !Task.isCancelled, reseau.enLigne else { return }
        let installation = await decouverte.decouvrir(adresse, avec: parcours.service)
        guard !Task.isCancelled else { return }
        withAnimation(.smooth(duration: 0.4)) { parcours.reconnue = installation }
        if installation != nil { await reprendreSiGardee() }
    }

    /// Une session gardée au Trousseau : Face ID, puis le fil — sans mot de passe.
    private func reprendreSiGardee() async {
        guard let installation = parcours.reconnue, parcours.service.aUneSessionGardee(installation) else { return }
        do {
            try await parcours.service.reprendre(installation)
            parcours.ouvrir(installation)
        } catch {
            // Sans réseau, Face ID passé : la dernière lecture gardée, en consultation (#101).
            if parcours.entrerHorsLigne(installation, apres: error) == .ouverte { return }
            champ = .email
        }
    }

    /// L'écran de confirmation, ouvert par la garde ; le balayer, c'est renoncer.
    private var hoteAConfirmer: Binding<Installation?> {
        Binding(get: { parcours.garde.aConfirmer }, set: { if $0 == nil { parcours.garde.renoncer() } })
    }

    private func seConnecter() async {
        guard let installation = parcours.reconnue else { return }
        guard reseau.enLigne else { return montrer(.horsLigne) }
        champ = nil
        enCours = true
        defer { enCours = false }
        do {
            // Un hôte jamais vu : rien ne part, la garde ouvre l'écran de confirmation.
            guard
                try await parcours.garde.connecter(
                    installation, origine: origine(installation), email: email, motDePasse: motDePasse)
            else { return }
            motDePasse = ""
            await entrer(installation, email: email)
        } catch {
            montrer(ErreurService.depuis(error))
        }
    }

    /// Ce qui suit une session ouverte, par le mot de passe ou par une passkey (#725) : le
    /// même chemin, comme `entrer` sur le site.
    private func entrer(_ installation: Installation, email: String?) async {
        reussite += 1
        if let email, !email.isEmpty { parcours.connues.retenirIdentifiant(email, pour: installation) }
        // Face ID déjà accepté ici (jeton périmé, visage changé) : la session neuve
        // remplace l'ancienne au Trousseau, sans redemander.
        if parcours.service.aUneSessionGardee(installation) {
            _ = await parcours.service.activerFaceID(installation)
        }
        await parcours.ouvrirApresLeCompte(installation)
    }

    private func montrer(_ nouvelle: ErreurService) {
        withAnimation(.snappy) { erreur = nouvelle }
    }
}

/// L'aide de la démo : où lire le mot de passe public du personnage choisi.
private struct AideDemo: View {
    let texte: String
    @Environment(\.palette) private var palette
    @Environment(\.openURL) private var ouvrirLien

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(texte, systemImage: "info.circle.fill")
                .font(.subheadline)
                .foregroundStyle(palette.text)
            if let page = ContenuVitrine.pageIdentifiantsDemo() {
                Button("Voir les identifiants publics") { ouvrirLien(page) }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(palette.primary)
                    .frame(minHeight: Mise.cible)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.primaryLight, in: .rect(cornerRadius: Mise.rayon, style: .continuous))
    }
}

extension ConnexionView {
    @ViewBuilder
    private func entreeParPasskey(_ installation: Installation) -> some View {
        let voie = parcours.service.voieDeLaPasskey(installation)
        if voie != .aucune {
            EntreeParPasskey(
                installation: installation, voie: voie, origine: origine(installation), occupe: enCours,
                reprise: reprisePasskey
            ) { adresse in
                // L'adresse vient du serveur, pas de la personne : elle se confirmera (#82).
                adresseAConfirmer = (adresse, .lien)
                saisieResidence = AdresseInstallation.enSaisie(adresse)
            } entrer: { email in
                await entrer(installation, email: email)
            }
            .transition(.opacity)
        }
    }

    private func origine(_ installation: Installation) -> OrigineAdresse {
        adresseAConfirmer.flatMap { $0.adresse == installation.adresse ? $0.origine : nil } ?? .saisie
    }

    private func reprendreLaPasskey() {
        guard passkeyConfirmee else { return }
        passkeyConfirmee = false
        reprisePasskey += 1
    }

    /// Une résidence CONNUE garde le contrat de sa dernière ouverture : d'avant la passkey,
    /// elle n'offrirait pas « Se connecter avec une passkey » à l'administrateur qui en a
    /// besoin pour entrer (#725). GET /config se relit, tant que la passkey ne s'offre pas (#804) ;
    /// une résidence jamais vue, elle, sort de la découverte.
    private func relirePourLaPasskey() async {
        guard let installation = parcours.reconnue, reseau.enLigne,
            !parcours.service.passkeysOffertes(installation),
            parcours.connues.liste.contains(where: { $0.adresse == installation.adresse }),
            let servie = try? await parcours.service.decouvrir(installation.adresse),
            parcours.reconnue?.adresse == installation.adresse
        else { return }
        parcours.connues.noterServie(servie, pour: installation)
        var relue = installation
        relue.reprendreServi(servie)
        guard relue != installation else { return }
        withAnimation(.snappy) { parcours.reconnue = relue }
    }
}

#if DEBUG
extension ConnexionView {
    /// Le focus, en valeur fermée, pour la trace des builds de test (#736).
    private var champTrace: TraceDuFocus.Champ {
        switch champ {
        case .email: .courriel
        case .motDePasse: .motDePasse
        case nil: .aucun
        }
    }
}
#endif
