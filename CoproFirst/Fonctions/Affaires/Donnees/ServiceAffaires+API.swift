// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// Le menu Affaires par le client GÉNÉRÉ — aucune route écrite à la main.
extension ServiceAPI: ServiceAffaires {
    func affaires(_ installation: Installation) async throws -> [Affaire] {
        // Le corps gardé : les suites et la main s'y relisent un à un (#3853, #4056).
        let client = client(installation.adresse)
        let servie = try await appeler { try await CorpsServi.garder { try await client.getTickets() } }
        switch servie.sortie {
        case .ok(let ok):
            let auDessus = AuDessusDeLaListe(corps: servie.corps)
            return try ok.body.json.map { ticket in
                var affaire = Affaire(ticket: ticket)
                affaire.suites = auDessus.nombre(ticket.id)
                affaire.quiALaMain = auDessus.quiALaMain(ticket)
                affaire.standByReprise = auDessus.standBy(ticket.id)
                return affaire
            }
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    func rechercher(_ terme: String, dans installation: Installation) async throws -> [Int] {
        let sortie = try await appeler {
            try await client(installation.adresse).getTicketsRecherche(query: .init(q: terme))
        }
        switch sortie {
        case .ok(let ok):
            // Une affaire peut répondre par plusieurs endroits : la première fait son rang.
            var vus = Set<Int>()
            return try ok.body.json.map(\.ticketId).filter { vus.insert($0).inserted }
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    func offrirMeConcerne(_ installation: Installation) async -> Bool {
        // Une lecture qui échoue tait la pastille, sans gêner la liste (`offrirLaPastille`).
        guard
            case .ok(let ok) = try? await client(installation.adresse).getLotsMesPerimetres(),
            let mes = try? ok.body.json
        else { return false }
        return !mes.batiments.isEmpty || !mes.desservis.isEmpty
    }

    func creer(_ saisie: SaisieAffaire, dans installation: Installation) async throws -> Affaire {
        guard let categorie = Components.Schemas.CategorieTicket(rawValue: saisie.categorie) else {
            throw ErreurAffaires.categorieInconnue
        }
        let corps = Components.Schemas.TicketCreate(
            categorie: categorie, description: saisie.descriptionHTML,
            perimetreCible: saisie.perimetre.map { [$0] },
            titre: saisie.titre.trimmingCharacters(in: .whitespacesAndNewlines), urgente: saisie.urgente)
        let sortie = try await appeler {
            try await client(installation.adresse).postTickets(body: .json(corps))
        }
        switch sortie {
        case .created(let cree): return Affaire(ticket: try cree.body.json)
        case .unprocessableContent: throw ErreurAffaires.saisieRefusee
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }

    func candidatesALaFusion(_ affaire: Affaire, dans installation: Installation) async throws -> Int {
        let sortie = try await appeler {
            try await client(installation.adresse).getTicketsTicketIdFusion(
                path: .init(ticketId: affaire.id))
        }
        switch sortie {
        case .ok(let ok): return try ok.body.json.count
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    func deplacer(_ affaire: Affaire, vers statut: String, dans installation: Installation) async throws {
        let corps = Components.Schemas.TicketEvolutionCreate(
            notifier: false, nouveauStatut: .init(rawValue: statut), _type: "etat")
        try await ChampsDeSuite(etat: statut).joints {
            try await ajouterEvolution(
                corps, a: affaire.id, dans: installation, siInvalide: ErreurAffaires.saisieRefusee)
        }
    }

    func archiver(_ affaire: Affaire, dans installation: Installation) async throws -> Affaire {
        var archivee = Affaire(
            ticket: try await modifierAffaire(
                affaire.id, .init(archiveManuel: true), dans: installation, siInvalide: ErreurAffaires.saisieRefusee))
        // La réponse du geste se lit sans son corps : la pastille, les prestataires, le nombre de
        // suites, la main et le stand-by restent ceux qu'on lisait.
        archivee.lecture = affaire.lecture
        archivee.prestataires = affaire.prestataires
        archivee.suites = affaire.suites
        archivee.quiALaMain = affaire.quiALaMain
        archivee.standByReprise = affaire.standByReprise
        return archivee
    }
}

extension Affaire {
    init(ticket: Components.Schemas.TicketRead) {
        self.init(
            id: ticket.id, numero: ticket.numero, titre: ticket.titre, apercu: ticket.description,
            creeLe: ticket.creeLe, misAJourLe: ticket.misAJourLe, statut: ticket.statut,
            statutLibelle: ticket.statutLibelle, close: ticket.close,
            categorie: ticket.categorie, categorieLibelle: ticket.categorieLibelle, urgente: ticket.urgente,
            meConcerne: ticket.meConcerne, archivee: ticket.archivee ?? false,
            suiviKanban: ticket.suiviKanban ?? false, natures: ticket.natures ?? [],
            prestataires: PrestataireAffaire.liste(ticket).map(\.nom),
            perimetres: ticket.perimetreCible ?? [],
            lieu: ticket.lieuServi, messages: nil, colonne: ticket.colonneKanban,
            peutDeplacer: ticket.peutDeplacerAuKanban ?? false, peutArchiver: ticket.peutArchiver ?? false)
        // « Qui la lit », servie (`lecture`, contrat 1.22.0, #129).
        lecture = ticket.lecture.map(Lecture.init)
        epingle = ticket.epingle ?? false
    }
}

extension Components.Schemas.TicketRead {
    /// Le lieu que le serveur SERT (`perimetre_libelle`) : vide pour le périmètre par
    /// défaut, qu'il tait — l'app ne recompose pas l'arbre des périmètres.
    var lieuServi: String? { perimetreLibelle.flatMap { $0.isEmpty ? nil : $0 } }
}

/// Ce qu'un geste du menu peut rencontrer, en une phrase.
///
/// Un geste refusé par la route (403…) dit la phrase du serveur : il arrive en
/// `.service(.refus(…))`, par `ServiceAPI.refus` (#41) — jamais une phrase écrite ici.
enum ErreurAffaires: Error, Equatable, Sendable {
    /// 422 : le serveur refuse la saisie (un champ manque ou n'est pas permis).
    case saisieRefusee
    case categorieInconnue
    /// Le service de la session ne réalise pas `ServiceAffaires` : un défaut de l'app,
    /// dit à l'écran — jamais une liste vide qui laisserait croire qu'il n'y a rien.
    case serviceAbsent
    case service(ErreurService)

    var phrase: String {
        switch self {
        case .saisieRefusee: Langue.texte("La résidence a refusé l'enregistrement. Vérifiez la saisie, puis réessayez.")
        case .categorieInconnue: Langue.texte("Cette catégorie n'est pas connue de la résidence.")
        case .serviceAbsent: Langue.texte("Les dossiers ne sont pas disponibles dans cette version de l'app.")
        case .service(let erreur): erreur.phrase
        }
    }

    static func depuis(_ erreur: any Error) -> ErreurAffaires {
        (erreur as? ErreurAffaires) ?? .service(ErreurService.depuis(erreur))
    }
}
