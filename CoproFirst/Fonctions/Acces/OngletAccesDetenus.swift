// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Les onglets « Mes badges d’accès (Vigik) » et « Télécommandes de parking »
/// (`OngletAcces.svelte`) : ce que l'on détient, et le geste « Signaler perdu » ;
/// au locataire, ce que son bailleur lui a confié ; au bailleur, ce qu'il a confié.
struct OngletAccesDetenus: View {
    let type: TypeAcces
    let installation: Installation
    let service: any ServiceAcces
    let etat: EtatAcces
    /// Change après une déclaration : la liste se relit.
    let version: Int

    var body: some View {
        let service = service
        let installation = installation
        let droits = etat.droits
        Chargement(
            charger: {
                try await DonneesAcces.lire(installation, service: service, droits: droits)
            },
            contenu: { donnees, _ in
                ContenuAcces(
                    type: type, donnees: donnees, etat: etat, installation: installation, service: service)
            },
            squelette: { SqueletteAcces() }
        )
        .id("\(type.rawValue)-\(version)")
    }
}

/// Ce que l'onglet lit : les deux familles (la vue par locataire les réunit), et,
/// selon le rôle, ce qui a été reçu d'un bailleur.
struct DonneesAcces: Sendable {
    var vigiks: [AccesDetenu]
    var telecommandes: [AccesDetenu]
    var recus: [AccesDetenu]
    /// Mes demandes de badge (#908) ; `nil` : leur lecture a échoué.
    var demandes: [DemandeSuivie]? = []

    func detenus(_ type: TypeAcces) -> [AccesDetenu] { type == .vigik ? vigiks : telecommandes }

    static func lire(
        _ installation: Installation, service: any ServiceAcces, droits: DroitsAcces
    ) async throws -> DonneesAcces {
        async let vigiks = service.mesAcces(.vigik, dans: installation)
        async let telecommandes = service.mesAcces(.telecommande, dans: installation)
        // Un échec ici ne retire pas les badges de l'écran : la section le dit.
        async let demandes: [DemandeSuivie]? = try? await service.mesDemandes(installation)
        let recus = droits.locataire ? ((try? await service.accesRecus(installation)) ?? []) : []
        return DonneesAcces(
            vigiks: try await vigiks, telecommandes: try await telecommandes, recus: recus,
            demandes: await demandes)
    }
}

private struct ContenuAcces: View {
    let type: TypeAcces
    @State var donnees: DonneesAcces
    let etat: EtatAcces
    let installation: Installation
    let service: any ServiceAcces
    @State private var aSignaler: AccesDetenu?
    /// La feuille « Confier » ouverte, et l'accès que la personne extérieure rend (#720).
    @State private var aConfier: AccesDetenu?
    @State private var aReprendre: AccesDetenu?
    @State private var erreur: String?

    init(
        type: TypeAcces, donnees: DonneesAcces, etat: EtatAcces, installation: Installation,
        service: any ServiceAcces
    ) {
        self.type = type
        _donnees = State(initialValue: donnees)
        self.etat = etat
        self.installation = installation
        self.service = service
    }

    // `recharger` de la vue par locataire relit `donnees`, l'état gardé de cet écran (#722) : celui de
    // `Chargement` reconstruit l'écran à identité inchangée, et SwiftUI garde l'état d'avant.
    var body: some View {
        let detenus = donnees.detenus(type)
        VStack(alignment: .leading, spacing: 12) {
            if let erreur { MessageErreur(texte: erreur) }
            // Un locataire sans objet ne voit pas la section ; tous les autres la voient.
            if !detenus.isEmpty || !etat.droits.locataire {
                Intertitre(titre: type == .vigik ? TextesAcces.badgesVigik : TextesAcces.telecommandes)
                if detenus.isEmpty {
                    NoteAcces(
                        texte: type == .vigik ? TextesAcces.aucunBadge : TextesAcces.aucuneTelecommande,
                        pictogramme: type == .vigik ? "tag" : "antenna.radiowaves.left.and.right")
                } else {
                    Carte {
                        VStack(spacing: 0) {
                            ForEach(Array(detenus.enumerated()), id: \.element.id) { rang, acces in
                                if rang > 0 { Divider().padding(.vertical, 8) }
                                LigneAcces(
                                    acces: acces, confiable: acces.confiable,
                                    montrerRemise: !etat.droits.locataire,
                                    signaler: { aSignaler = acces }, confier: { aConfier = acces },
                                    reprendre: { aReprendre = acces })
                            }
                        }
                    }
                }
            }
            if etat.droits.locataire { AccesConfies(recus: donnees.recus) }
            MesDemandesDeBadge(demandes: donnees.demandes ?? [], illisibles: donnees.demandes == nil) {
                await confirmerLaListe($0)
            }
            if etat.droits.bailleur, !etat.baux.isEmpty {
                VueParLocataire(
                    baux: etat.baux, objets: donnees.vigiks + donnees.telecommandes, installation: installation,
                    service: service, etat: etat, recharger: {
                        Task {
                            await relire()
                            await etat.relireLesBadges(installation, avec: service)
                        }
                    })
            }
        }
        .confirmationDialog(
            TextesAcces.signalerPerduQuestion,
            isPresented: Binding(get: { aSignaler != nil }, set: { if !$0 { aSignaler = nil } }),
            titleVisibility: .visible,
            presenting: aSignaler
        ) { acces in
            Button(TextesAcces.signalerPerdu, role: .destructive) { Task { await signaler(acces) } }
                .accessibilityIdentifier("acces.perdu.confirmer")
            Button(TextesAcces.annuler, role: .cancel) { aSignaler = nil }
        }
        .confirmationDialog(
            TextesPersonneExterieure.reprendreQuestion,
            isPresented: Binding(get: { aReprendre != nil }, set: { if !$0 { aReprendre = nil } }),
            titleVisibility: .visible,
            presenting: aReprendre
        ) { acces in
            Button(TextesPersonneExterieure.reprendre, role: .destructive) { Task { await reprendre(acces) } }
                .accessibilityIdentifier("acces.reprendre.confirmer")
            Button(TextesAcces.annuler, role: .cancel) { aReprendre = nil }
        }
        .sheet(item: $aConfier, onDismiss: { etat.avis.feuilleFermee() }, content: { acces in
            ConfierAccesView(acces: acces, installation: installation, service: service) { phrase in
                etat.avis.direApresFermeture(phrase)
                Task { await relire() }
            }
            .feuilleACrans()
        })
    }

    /// « Ma liste est à jour » : le conseil en est informé, et la demande se relit sans son encart (#908).
    private func confirmerLaListe(_ demande: DemandeSuivie) async {
        let dite = await etat.avis.agir(avec: service, reussite: TextesDemandesDeBadge.conseilInforme) {
            try await $0.listeVerifiee(demande.id, dans: installation)
        }
        if dite { await relire() }
    }

    /// Elle a rendu l'accès : sa fiche s'efface au serveur, la liste se relit (#720).
    private func reprendre(_ acces: AccesDetenu) async {
        aReprendre = nil
        do {
            try await service.reprendre(acces, dans: installation)
            erreur = nil
            etat.annoncer(TextesPersonneExterieure.repris)
            await relire()
        } catch {
            erreur = ErreurService.depuis(error).phrase
        }
    }

    /// Après un accès confié ou repris, les deux listes se relisent au serveur, comme le site
    /// (`relireMesBadges`) : il a aussi retiré l'accès de la main du compte. Un échec garde la
    /// liste d'avant ; le geste, lui, est fait.
    private func relire() async {
        guard let lues = try? await DonneesAcces.lire(installation, service: service, droits: etat.droits) else {
            return
        }
        withAnimation(.snappy(duration: 0.25)) { donnees = lues }
    }

    private func signaler(_ acces: AccesDetenu) async {
        aSignaler = nil
        do {
            try await service.signalerPerdu(acces, dans: installation)
            // Comme le site : le statut passe à « perdu » sans relire la liste.
            let marque = { (liste: [AccesDetenu]) in
                liste.map { lu in
                    var marque = lu
                    if lu.id == acces.id { marque.statut = "perdu" }
                    return marque
                }
            }
            withAnimation(.snappy(duration: 0.25)) {
                if type == .vigik {
                    donnees.vigiks = marque(donnees.vigiks)
                } else {
                    donnees.telecommandes = marque(donnees.telecommandes)
                }
            }
            erreur = nil
            etat.annoncer(TextesAcces.signalementEnregistre)
            // Perdu, il n'est plus en main de personne : le serveur a effacé la fiche de la
            // personne extérieure (#720) — la liste se relit pour ne plus la montrer.
            if acces.personneExterieure != nil { await relire() }
        } catch {
            erreur = ErreurService.depuis(error).phrase
        }
    }
}

/// Une ligne : le code en chasse fixe, son statut, et « Signaler perdu » s'il est actif ; sous
/// elle, « Chez le locataire », le lot et la date de modification (`DetailsAcces`), la personne
/// extérieure qui l'a en main, la note du conseil pour l'occupant, et les gestes « Confier »,
/// « Modifier la personne », « Reprendre » quand le serveur les permet (#720, `MesAcces.svelte`).
private struct LigneAcces: View {
    let acces: AccesDetenu
    let confiable: Bool
    /// Dire « Chez le locataire » : à qui n'est pas ce locataire (`montrerRemise` du site).
    let montrerRemise: Bool
    let signaler: () -> Void
    let confier: () -> Void
    let reprendre: () -> Void
    @Environment(\.palette) private var palette
    @Environment(\.dynamicTypeSize) private var taille

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ligne
            DetailsAcces(acces: acces, montrerRemise: montrerRemise)
            if let personne = acces.personneExterieure {
                MentionPersonneExterieure(personne: personne)
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("acces.personne.\(acces.id)")
            }
            if let note = acces.noteOccupant { NoteDuConseil(note: note, id: acces.id) }
            if confiable {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 16) { gestes }
                    VStack(alignment: .leading, spacing: 0) { gestes }
                }
            }
        }
        .accessibilityElement(children: .contain)
    }

    /// « Confier » ou « Modifier la personne » (une fiche lue), puis « Reprendre » si quelqu'un
    /// l'a en main, sa fiche masquée comprise (`ConfierBadge.svelte`).
    @ViewBuilder
    private var gestes: some View {
        let corrigeable = acces.ficheACorriger != nil
        geste(corrigeable ? TextesPersonneExterieure.modifier : TextesPersonneExterieure.confier, "confier", confier)
        if acces.personneExterieure != nil { geste(TextesPersonneExterieure.reprendre, "reprendre", reprendre) }
    }

    private func geste(_ libelle: String, _ identifiant: String, _ action: @escaping () -> Void) -> some View {
        Button(libelle, action: action)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(palette.primary)
            .frame(minHeight: Mise.cible)
            .gesteEnLigne()
            .accessibilityIdentifier("acces.\(identifiant).\(acces.id)")
    }

    @ViewBuilder
    private var ligne: some View {
        let statut = LibellesAcces.statutAcces(acces.statut)
        let disposition =
            taille.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 12))
        disposition {
            Text(acces.code)
                .font(.body.monospaced())
                .foregroundStyle(palette.text)
                .textSelection(.enabled)
            PastilleTeinte(libelle: statut.libelle, badge: statut.badge)
            if !taille.isAccessibilitySize { Spacer(minLength: 0) }
            if acces.statut == "actif" {
                Button(TextesAcces.signalerPerdu, action: signaler)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(palette.danger)
                    .frame(minHeight: Mise.cible)
                    .accessibilityIdentifier("acces.perdu.\(acces.id)")
            }
        }
        .accessibilityElement(children: .contain)
    }
}

/// « Accès confiés par votre bailleur » (`AccesConnexes.svelte`) — sous les deux onglets.
private struct AccesConfies: View {
    let recus: [AccesDetenu]
    @Environment(\.palette) private var palette

    var body: some View {
        Intertitre(titre: TextesAcces.accesConfies)
        if recus.isEmpty {
            NoteAcces(texte: TextesAcces.aucunAccesConfie)
        } else {
            Text(TextesAcces.accesConfiesIntro).font(.subheadline).foregroundStyle(palette.textMuted)
            Carte {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(recus) { acces in
                        let statut = LibellesAcces.statutAcces(acces.statut)
                        HStack(spacing: 10) {
                            Text(acces.code).font(.body.monospaced())
                            Text(LibellesAcces.typeAcces(acces.type))
                                .font(.subheadline)
                                .foregroundStyle(palette.textMuted)
                            Spacer(minLength: 0)
                            PastilleTeinte(libelle: statut.libelle, badge: statut.badge, compacte: true)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }
}

/// Le squelette : trois lignes grisées aux identifiants propres.
struct SqueletteAcces: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Intertitre(titre: TextesAcces.badgesVigik)
            Carte {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(0..<3, id: \.self) { _ in
                        HStack {
                            Text("XXXXXXXX").font(.body.monospaced())
                            Text("Actif")
                            Spacer()
                        }
                    }
                }
            }
        }
    }
}
