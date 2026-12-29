// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

#if DEBUG
/// Les gestes du bandeau sur l'API simulée : les affaires inventées
/// (`ServiceSimule.affaires(_:)`) changent comme le serveur les changerait, le temps
/// de la session — une réponse rejoint le fil des messages, une suite l'Historique,
/// l'archivage retire 📦.
extension ServiceSimule: ServiceGestesAffaire {
    /// « Répondre » (`ServiceCoproFirst`) : un message du compte simulé, que le serveur
    /// double d'une suite « reponse » portant son texte (`add_message`, `messages.py`).
    func repondre(_ texte: String, a affaire: Int, dans installation: Installation) async throws {
        try await Task.sleep(for: .milliseconds(300))
        let contenu = TexteDuSite.html(saisi: texte)
        try changerAffaireSimulee(affaire) { detail in
            guard !detail.fusionnee else {
                throw ErreurService.refus(
                    .init(phrase: "Ce dossier a été fusionné : son suivi se poursuit dans le dossier principal"))
            }
            detail.messages.append(
                MessageAffaire(
                    id: (detail.messages.map(\.id).max() ?? 500) + 1, contenu: contenu, date: .now, deMoi: true,
                    nom: "Camille ESSAI", qualite: nil, interne: false, pieces: .aucune))
            detail.suites.append(
                SuiteAffaire(
                    id: (detail.suites.map(\.id).max() ?? 0) + 1, type: "reponse", date: .now,
                    auteur: "Camille Essai", contenu: contenu, ancienStatut: nil, nouveauStatut: nil))
        }
    }

    func ajouterSuite(_ suite: SaisieSuite, a affaire: Int, dans installation: Installation) async throws {
        try await Task.sleep(for: .milliseconds(300))
        try changerAffaireSimulee(affaire) { detail in
            guard detail.droits.changerEtat else { throw ErreurService.refus(.init(phrase: "Action non autorisée")) }
            let trace = try Self.daterLaFin(suite, a: &detail) + Self.appliquerLaPause(suite, a: &detail)
            detail.suites.append(
                SuiteAffaire(
                    id: (detail.suites.map(\.id).max() ?? 0) + 1, type: suite.type, date: .now,
                    auteur: "Le conseil syndical",
                    contenu: ((suite.texte.isEmpty ? "" : TexteDuSite.html(saisi: suite.texte)) + trace).nulSiVide,
                    ancienStatut: suite.changeEtat ? detail.statut : nil,
                    nouveauStatut: suite.changeEtat ? suite.statut : nil))
            // Comme le vrai serveur, le simulé sert l'état en clair avec l'affaire.
            if suite.changeEtat { detail.statutLibelle = MagasinAffairesSimule.libelle(statut: suite.statut) }
            detail.statut = suite.statut
        }
    }

    /// « À confirmer » et sa sortie, comme `utils/cloture_a_confirmer.dater_l_etat` du serveur (coprofirst#4298) :
    /// l'instant de la mise à confirmer, puis la date de fin et ses refus. Rend la ligne que le fil en garde.
    private static func daterLaFin(_ suite: SaisieSuite, a detail: inout DetailAffaire) throws -> String {
        guard suite.changeEtat else { return "" }
        let sortie = detail.statut == FinDeSuite.aConfirmer && MagasinAffairesSimule.close(suite.statut)
        let jour = suite.dateFinEnvoyee
        if let jour {
            guard sortie else {
                throw ErreurService.refus(.init(phrase: "La date de fin se choisit en sortant de « À confirmer »"))
            }
            guard (FormatsDuSite.jourISO(detail.creeLe)...FormatsDuSite.jourISO(.now)).contains(jour) else {
                throw ErreurService.refus(.init(phrase: "La date de fin se situe entre l'ouverture et aujourd'hui"))
            }
        }
        if suite.statut == FinDeSuite.aConfirmer { detail.aConfirmerLe = .now }
        guard sortie else { return "" }
        let fin = FormatsDuSite.lire(jour) ?? detail.aConfirmerLe ?? detail.creeLe
        return "<p><em>Date de fin : \(FormatsDuSite.dateLongue(fin))</em></p>"
    }

    /// Le stand-by, comme `utils/stand_by.appliquer` du serveur (coprofirst#4298) : un nouvel état lève la
    /// pause, puis la case se joue ; ses refus sont les siens. Rend la ligne que le fil en garde.
    private static func appliquerLaPause(_ suite: SaisieSuite, a detail: inout DetailAffaire) throws -> String {
        if suite.changeEtat { detail.standByReprise = nil }
        guard let pause = suite.pauseEnvoyee else { return "" }
        guard detail.referentiels.poseLesReservees else {
            throw ErreurService.refus(.init(phrase: "Seul le conseil syndical met un dossier en stand-by"))
        }
        guard pause.standBy else {
            defer { detail.standByReprise = nil }
            return detail.standByReprise == nil ? "" : "<p><em>Fin du stand-by</em></p>"
        }
        guard !detail.estActualite, !MagasinAffairesSimule.close(suite.statut) else {
            throw ErreurService.refus(.init(phrase: "Un dossier clos ou une actualité ne se met pas en stand-by"))
        }
        guard let reprise = pause.standByReprise, reprise > FormatsDuSite.jourISO(.now) else {
            throw ErreurService.refus(.init(phrase: "Le stand-by demande une date de reprise à venir"))
        }
        guard !suite.texte.isEmpty else {
            throw ErreurService.refus(.init(phrase: "Le stand-by demande un commentaire"))
        }
        detail.standByReprise = reprise
        return "<p><em>En stand-by jusqu'au \(FormatsDuSite.dateLongue(reprise))</em></p>"
    }

    func enregistrer(_ edition: EditionAffaire, de affaire: Int, dans installation: Installation) async throws {
        try await Task.sleep(for: .milliseconds(300))
        let lieux = try FixturesPerimetres.lus()
        let annuaire = try FixturesPrestataires.lus(archives: false)
        try changerAffaireSimulee(affaire) { detail in
            // Les deux refus du serveur (`update_ticket`) : sans crayon, rien ; un contenu
            // touché sans le droit sur le contenu, son refus à lui.
            guard detail.droits.corriger else { throw ErreurService.refus(.init(phrase: "Accès refusé")) }
            let contenu = edition.titre ?? edition.descriptionHTML ?? edition.categorie
            guard detail.droits.modifier || (contenu == nil && edition.perimetres == nil) else {
                throw ErreurService.refus(.init(phrase: "Modification impossible : le ticket n'est plus ouvert"))
            }
            detail.titre = edition.titre ?? detail.titre
            detail.description = edition.descriptionHTML ?? detail.description
            detail.categorie = edition.categorie ?? detail.categorie
            detail.urgente = edition.urgente ?? detail.urgente
            // La liste entière remplace l'ancienne ; sans le droit, elle est ignorée, comme
            // le serveur l'ignore (#181) ; un prestataire inconnu, son refus (404).
            if let ids = edition.prestataires, detail.droits.changerPrestataires {
                detail.prestataires = try ids.map { id in
                    guard let connu = annuaire.first(where: { $0.id == id }) else {
                        throw ErreurService.refus(.init(phrase: "Prestataire introuvable"))
                    }
                    return PrestataireAffaire(id: id, nom: connu.nom)
                }
            }
            if let codes = edition.perimetres {
                // Sans lieu, le serveur pose le défaut qu'il désigne.
                let code = codes.first ?? Perimetre.codeParDefaut(lieux)
                detail.perimetres = code.map { [$0] } ?? []
                detail.lieu = lieux.first { $0.code == code }?.libelle
            }
        }
    }

    func regler(
        _ option: OptionAffaire, active: Bool, de affaire: Int, dans installation: Installation
    ) async throws {
        try await Task.sleep(for: .milliseconds(250))
        try changerAffaireSimulee(affaire) { detail in
            if option.cle == "epingle" { detail.epingle = active } else { detail.urgente = active }
        }
    }

    func archiverAffaire(_ affaire: Int, dans installation: Installation) async throws {
        try await Task.sleep(for: .milliseconds(250))
        try changerAffaireSimulee(affaire) { $0.archivee = true }
    }

    /// Au premier usage, aucune affaire n'a encore changé.
    private static func aucuneChangee() -> [Int: DetailAffaire] { [:] }

    /// L'affaire telle que la session l'a laissée — ou telle qu'inventée, au premier usage.
    func detailSimule(_ id: Int) throws -> DetailAffaire {
        try changerAffaireSimulee(id) { _ in }
    }

    /// Le rendez-vous servi (`FixturesDetailAffaire.agenda`) ; une affaire sans rendez-vous
    /// répond 404, comme le serveur.
    func rendezVous(de affaire: Int, dans installation: Installation) async throws -> RendezVousAffaire {
        try await Task.sleep(for: .milliseconds(200))
        guard let servi = try FixturesDetailAffaire.rendezVous(affaire) else {
            throw ErreurService.introuvable
        }
        return servi
    }

    /// La décision sur la proposition de reclassement (#717), comme `reclassement.py` du serveur :
    /// acceptée, le dossier prend la catégorie et la lecture proposées ; refusée, il se clôt.
    /// Décidée, la proposition s'en va : un second envoi répond 404.
    func deciderReclassement(accepter: Bool, de affaire: Int, dans installation: Installation) async throws {
        try await Task.sleep(for: .milliseconds(300))
        try changerAffaireSimulee(affaire) { detail in
            guard let proposition = detail.reclassement else {
                throw ErreurService.refus(.init(phrase: "Aucune proposition de reclassement en cours"))
            }
            if accepter {
                (detail.categorie, detail.lecture) = (proposition.categorie, proposition.lecture)
            } else {
                (detail.statut, detail.statutLibelle, detail.close) = ("résolu", "Résolu", true)
            }
            detail.reclassement = nil
        }
    }

    /// Un geste sur l'affaire `id` du magasin de la session — aussi pour ceux de son
    /// Historique (`ServiceSimule+Historique.swift`).
    @discardableResult
    func changerAffaireSimulee(
        _ id: Int, _ geste: (inout DetailAffaire) throws -> Void
    ) throws -> DetailAffaire {
        let lecteur = DroitsOnglet(profil: profilSimule)
        let conseil = lecteur.cs
        return try modifierSimule(depuis: Self.aucuneChangee) { affaires in
            guard var detail = try affaires[id] ?? Self.affaires(id, conseil: conseil) else {
                throw ErreurService.introuvable
            }
            // Les gestes de chaque entrée, servis à CE compte : avant le geste, qui juge sur
            // eux comme le serveur ; après, pour une suite qu'il vient d'ajouter.
            let servir = { (affaire: inout DetailAffaire) in
                affaire.suites = affaire.suites.map { Self.servie($0, a: lecteur, fusionnee: affaire.fusionnee) }
            }
            servir(&detail)
            try geste(&detail)
            servir(&detail)
            // Servis à CE compte, comme le vrai serveur.
            detail.referentiels = try FixturesReferentielsAffaires.lus(
                moderateur: conseil, aConfirmer: residenceServie.sert(.aConfirmer))
            affaires[id] = detail
            return detail
        }
    }
}
#endif
