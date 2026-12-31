// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

#if DEBUG
/// Ce que le serveur simulé sert à la TV du compte (#443) : les jeux de démo de l'iPhone — la
/// cloche (`BoiteSimulee`), le Fil (`Apercu.fil`), les idées et annonces (`FixturesCommunaute`),
/// les sondages (`FixturesSondage`) —, composés par LA fonction du service réel
/// (`CompositionDuCompte`). Le registre de chaque élément est celui que le Fil de démo sert à
/// l'iPhone (`Apercu.fil`, #442) : jamais recalculé par la TV.
enum FilSimule {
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

    /// Une photo simulée (`-photos paysage,portrait…`, #928) : sa forme, ou une qui ne se lit pas, ou
    /// une qui n'arrive jamais. Son chemin la nomme ; `ServeurFilSimule` la sert.
    enum Photo: String, CaseIterable {
        case paysage, portrait, panorama, illisible, attente

        init(chemin: String) { self = Self.allCases.first { chemin.contains("-\($0.rawValue).") } ?? .paysage }

        var taille: CGSize {
            switch self {
            case .portrait: CGSize(width: 480, height: 640)
            case .panorama: CGSize(width: 1_600, height: 400)
            case .paysage, .illisible, .attente: CGSize(width: 640, height: 480)
            }
        }
    }

    /// Le libellé que `GET /flux` sert en `detail` d'un dossier (`flux/tickets.py` de coprofirst) : la
    /// démo de l'iPhone y met le texte, et la TV a montré ce libellé pour tout texte sans qu'aucun
    /// essai le voie (#928).
    static let evenements = [
        "ticket_ouvert": "Nouveau ticket", "ticket_mis_a_jour": "Mise à jour", "ticket_resolu": "Résolu en 02j04h10'",
    ]
    /// L'extrait servi du dossier 41, à la longueur que le serveur coupe (300 caractères).
    static let descriptif41 = """
        De l'eau coule du plafond au niveau -1, devant la place 12, depuis ce matin. La flaque gagne l'allée et \
        rend le sol glissant : merci de contourner par la rampe nord. Le plombier passe dans la matinée ; l'arrivée \
        d'eau du local technique restera coupée jusqu'à la fin de…
        """

    static func fil(
        sans manques: Set<Manque> = [], plein: Bool = false, photos: [Photo]? = nil
    ) throws -> FilDuHall {
        var fil = try CompositionDuCompte.fil(lecture(sans: manques, plein: plein, photos: photos))
        // La petite annonce à la une porte les mêmes : la rangée de sa tuile ouverte est la même vue.
        if let photos, !fil.communaute.annonces.isEmpty {
            fil.communaute.annonces[0].photos = chemins(photos, "annonce-21")
        }
        return fil
    }

    private static func chemins(_ photos: [Photo], _ dossier: String) -> [String] {
        photos.enumerated().map { "/uploads/\(dossier)-\($0.offset + 1)-\($0.element.rawValue).jpg" }
    }

    /// La lecture du compte de démo, telle que les routes du compte la serviraient.
    static func lecture(
        sans manques: Set<Manque> = [], plein: Bool = false, photos: [Photo]? = nil
    ) throws -> LectureDuCompte {
        var fil = Apercu.fil.map { commeServi($0, photos: photos) }
        if plein {
            fil = fil.map { element in
                var servi = element
                servi.registre = registresPlein[element.id] ?? .fil
                return servi
            }
        }
        if manques.contains(.urgence) { fil.removeAll { $0.registre == .urgent } }
        if manques.contains(.epingles) { fil.removeAll { $0.registre == .epingle } }
        return LectureDuCompte(
            alertes: manques.contains(.alertes) ? [] : BoiteSimulee.initiale(nombre: 4),
            fil: fil,
            sondages: manques.contains(.sondage) ? [] : try sondages(),
            idees: manques.contains(.idee) ? [] : try FixturesCommunaute.ideesLues(),
            annonces: manques.contains(.annonce) ? [] : try FixturesCommunaute.annoncesLues())
    }

    /// Un dossier à la forme du serveur : l'événement en `detail`, son texte en extrait brut ; et les
    /// photos demandées, sur le dossier 41.
    private static func commeServi(_ element: ElementDuFil, photos: [Photo]?) -> ElementDuFil {
        guard let evenement = evenements[element.type] else { return element }
        var servi = element
        let est41 = element.id == "ticket_ouvert:41"
        servi.descriptif = est41 ? descriptif41 : element.detail.map(TexteDuSite.apercu)
        servi.detail = evenement
        if est41, let photos {
            servi.pieces = PiecesJointes(urls: chemins(photos, "dossier-41"))
        }
        return servi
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
        let photo = FilSimule.Photo(chemin: chemin)
        switch photo {
        case .illisible: throw ErreurService.introuvable
        case .attente: try await Task.sleep(for: .seconds(3_600))
        case .paysage, .portrait, .panorama: break
        }
        return PhotoDessinee.jpeg(chemin, taille: photo.taille)
    }

    func demander(_ adresse: URL) async throws -> DemandeAppairageTV { try await ecran.demander(adresse) }

    func interroger(_ codeAppareil: String, _ adresse: URL) async throws -> ReponseAppairage {
        try await ecran.interroger(codeAppareil, adresse)
    }
}
#endif
