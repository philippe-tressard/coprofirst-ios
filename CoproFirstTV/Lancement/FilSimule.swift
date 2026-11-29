// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

#if DEBUG
/// Ce que le serveur simulé sert à la TV du compte (#443) : les jeux de démo de l'iPhone — la
/// cloche (`BoiteSimulee`), le Fil (`Apercu.fil`), les idées et annonces (`FixturesCommunaute`),
/// les sondages (`FixturesSondage`) —, composés par LA fonction du service réel
/// (`CompositionDuCompte`). Seul le registre de chaque élément est écrit ici, comme le serveur le
/// servirait (`FluxItem.registre`) : jamais recalculé par la TV.
enum FilSimule {
    /// Le registre servi de chaque élément du Fil de démo ; un élément absent est au fil.
    static let registres: [String: RegistreDuFil] = [
        "ticket_ouvert:41": .urgent,
        "publication:12": .epingle,
        "point_conseil:2": .epingle,
    ]

    /// Le pire que le serveur peut servir (`-fil-plein`) : trois urgences et cinq épinglés, les
    /// bornes du bandeau et de la règle du site (`PLAFOND_EPINGLES`) ; plus rien pour le carrousel.
    static let registresPlein: [String: RegistreDuFil] = [
        "ticket_ouvert:41": .urgent,
        "publication:12": .urgent,
        "ticket_mis_a_jour:38": .urgent,
        "point_conseil:2": .epingle,
        "sondage_ouvert:3": .epingle,
        "document:7": .epingle,
        "ticket_mis_a_jour:45": .epingle,
        "ticket_resolu:31": .epingle,
        "ticket_mis_a_jour:44": .epingle,
    ]

    /// Ce qui manque à une démo réglée (`-fil-sans urgence,annonce…`) : une rangée sans alerte ni
    /// urgence, une tuile de la communauté absente.
    enum Manque: String, CaseIterable { case alertes, urgence, epingles, sondage, idee, annonce }

    static func fil(sans manques: Set<Manque> = [], plein: Bool = false) throws -> FilDuHall {
        try CompositionDuCompte.fil(lecture(sans: manques, plein: plein))
    }

    /// La lecture du compte de démo, telle que les routes du compte la serviraient.
    static func lecture(sans manques: Set<Manque> = [], plein: Bool = false) throws -> LectureDuCompte {
        let table = plein ? registresPlein : registres
        var fil = Apercu.fil
        if manques.contains(.urgence) { fil.removeAll { table[$0.id] == .urgent } }
        if manques.contains(.epingles) { fil.removeAll { table[$0.id] == .epingle } }
        return LectureDuCompte(
            alertes: manques.contains(.alertes) ? [] : BoiteSimulee.initiale(nombre: 4),
            fil: fil, registres: fil.map { table[$0.id] ?? .fil },
            sondages: manques.contains(.sondage) ? [] : try sondages(),
            idees: manques.contains(.idee) ? [] : try FixturesCommunaute.ideesLues(),
            annonces: manques.contains(.annonce) ? [] : try FixturesCommunaute.annoncesLues())
    }

    /// Les sondages de la démo, tels que `GET /sondages` les lirait : les fiches de l'iPhone, le
    /// serveur simulé comptant un votant par vote d'option.
    private static func sondages() throws -> [SondageResume] {
        try Relecture.generee([Components.Schemas.SondageDetail].self, json: FixturesSondage.fiches).map { fiche in
            SondageResume(
                id: fiche.id, question: fiche.question, description: fiche.description, clotureLe: fiche.clotureLe,
                cloture: fiche.cloture ?? false, nbVotants: (fiche.options ?? []).reduce(0) { $0 + ($1.nbVotes ?? 0) },
                archivee: false, creeLe: fiche.creeLe)
        }
    }
}

/// Le serveur simulé de la TV du compte : le Fil composé, l'appairage et le jeton de
/// `ServeurEcranSimule`. Aucun réseau ; les photos sont dessinées.
actor ServeurFilSimule: ServiceFilDuHall {
    let ecran: ServeurEcranSimule
    private var lecture: Result<FilDuHall, ErreurService>
    private(set) var lectures = 0
    private(set) var jetonsPresentes: [JetonMasque] = []
    private(set) var photosLues: [String] = []

    init(ecran: ServeurEcranSimule = ServeurEcranSimule(), lecture: Result<FilDuHall, ErreurService>) {
        self.ecran = ecran
        self.lecture = lecture
    }

    func regler(lecture: Result<FilDuHall, ErreurService>) { self.lecture = lecture }

    func fil(_ adresse: URL, jeton: JetonMasque) async throws -> FilDuHall {
        lectures += 1
        jetonsPresentes.append(jeton)
        return try lecture.get()
    }

    func photo(_ chemin: String, _ adresse: URL, jeton: JetonMasque) async throws -> Data {
        photosLues.append(chemin)
        return PhotoDessinee.jpeg(chemin)
    }

    func demander(_ adresse: URL) async throws -> DemandeAppairageTV { try await ecran.demander(adresse) }

    func interroger(_ codeAppareil: String, _ adresse: URL) async throws -> ReponseAppairage {
        try await ecran.interroger(codeAppareil, adresse)
    }

    func affiches(_ adresse: URL, jeton: JetonMasque) async throws -> [AfficheHall] {
        try await ecran.affiches(adresse, jeton: jeton)
    }

    func image(_ affiche: Int, rang: Int, _ adresse: URL, jeton: JetonMasque) async throws -> Data {
        try await ecran.image(affiche, rang: rang, adresse, jeton: jeton)
    }
}
#endif
