// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Ce que lit la TV du compte, tel que l'iPhone le lit (#443) : les modèles de l'iPhone, lus par
/// SES lectures des types générés (`ElementDuFil(item:)`, `NotificationRecue(lue:)`,
/// `SondageResume(_:)`, `Idee(_:)`, `Annonce(_:)`) — jamais recopiés —, le registre servi de
/// chaque élément du Fil compris (`ElementDuFil.registre`, #442).
struct LectureDuCompte: Sendable {
    var alertes: [NotificationRecue] = []
    var fil: [ElementDuFil] = []
    var sondages: [SondageResume] = []
    var idees: [Idee] = []
    var annonces: [Annonce] = []
}

/// La lecture du compte composée en trois zones de la maquette 5.2 (#429) — UNE fonction, pour
/// le service réel (`ServiceEcranAPI`) et l'API simulée (`FilSimule`), testée seule.
///
/// - **Alertes** : celles de la cloche qui attendent d'être lues, en tête de la rangée du haut.
/// - **Fil** : le registre SERVI range chaque élément (urgent, épinglé, fil), lu comme l'iPhone
///   le lit (`ElementDuFil.registre`, #442) ; l'écran ne le recompose pas.
/// - **Communauté** : ce que le compte voit, rangé ici (choix à arbitrer, #443) — les sondages
///   ouverts, du plus récent ; les idées encore ouvertes ou retenues, de la plus soutenue ; les
///   petites annonces en cours, de la plus récente. Archivés, clos et annonces conclues n'y vont
///   jamais. Le menu Communauté les liste (#582) ; la tête de chaque liste est à la une.
enum CompositionDuCompte {
    /// Les urgences que tient la rangée du haut : le bandeau du site (3, « la taille d'un
    /// bandeau », `utils/registre_fil` du serveur). Les suivantes passent au carrousel, à leur
    /// place dans l'ordre servi : aucune n'est perdue.
    static let urgencesMax = 3
    /// Le statut d'une annonce encore offerte (`statutsAnnonce`, généré : « En cours »).
    static let annonceEnCours = "en_cours"
    /// Les statuts d'une idée encore à soutenir (`statutsIdee`, généré) : ni réalisée, ni rejetée.
    static let ideeVivante: Set<String> = ["ouverte", "retenue"]

    static func fil(_ lu: LectureDuCompte) -> FilDuHall {
        var urgences = 0
        let elements = lu.fil.map { element -> ElementDuHall in
            var registre = element.registre
            if registre == .urgent {
                urgences += 1
                if urgences > urgencesMax { registre = .fil }
            }
            // Un dossier (#928) : son texte est l'extrait servi — du texte brut, mis au format du
            // détail —, et son `detail` dit l'événement. Sans extrait, le libellé reste le texte.
            let extrait = element.descriptif.map(TexteDuSite.html(saisi:))
            return ElementDuHall(
                id: element.id, type: element.type, registre: registre, titre: element.titre,
                detail: extrait ?? element.detail, evenement: extrait == nil ? nil : element.detail,
                date: element.date, echeance: element.echeance?.libelle,
                lieu: element.lieu, photos: element.pieces.photos, lien: lien(element))
        }
        return FilDuHall(
            cloche: lu.alertes,
            elements: elements,
            communaute: CommunauteDuHall(
                sondages: sondages(lu.sondages), idees: idees(lu.idees), annonces: annonces(lu.annonces)))
    }

    /// Le chemin de l'élément sur le site, servi ; sinon celui de sa cible, depuis les routes
    /// GÉNÉRÉES des pages (`PagesParDefaut`).
    static func lien(_ element: ElementDuFil) -> String {
        if let servi = element.lienServi, !servi.isEmpty { return servi }
        switch element.cible {
        case .affaire(let id): return CheminDuSite.affaire(id) ?? "/"
        case .sondage(let id): return CheminDuSite.sondage(id) ?? "/"
        case .document: return route(CheminDuSite.pageResidence)
        case .resume(let lien): return lien ?? CheminDuSite.fil ?? "/"
        }
    }

    /// La route d'une page, celle de l'iPhone (`CheminDuSite.page`, #454) ; `/` si elle manque.
    static func route(_ page: String) -> String { CheminDuSite.page(page) ?? "/" }

    private static func sondages(_ sondages: [SondageResume]) -> [SondageALaUne] {
        sondages.filter { !$0.cloture && !$0.archivee }.sorted { $0.creeLe > $1.creeLe }.map {
            SondageALaUne(
                id: $0.id, question: $0.question, votants: $0.nbVotants, lien: CheminDuSite.sondage($0.id) ?? "/",
                detail: $0.description, clotureLe: $0.clotureLe)
        }
    }

    private static func idees(_ idees: [Idee]) -> [IdeeALaUne] {
        let vivantes = idees.filter { $0.archivee != true && ideeVivante.contains($0.statut) }
        return vivantes.sorted { ($0.nbVotes, $0.creeLe) > ($1.nbVotes, $1.creeLe) }.map {
            IdeeALaUne(
                id: $0.id, titre: $0.titre, soutiens: $0.nbVotes,
                lien: CheminDuSite.onglet("idees", de: route(CheminDuSite.pageCommunaute)),
                detail: $0.description)
        }
    }

    private static func annonces(_ annonces: [Annonce]) -> [AnnonceALaUne] {
        let enCours = annonces.filter { $0.statut == annonceEnCours && $0.archivee != true }
        return enCours.sorted { $0.creeLe > $1.creeLe }.map {
            AnnonceALaUne(
                id: $0.id, titre: $0.titre, prixCentimes: $0.prixCentimes, negociable: $0.negotiable ?? false,
                photos: ($0.photos ?? []).filter(Fichiers.estImage),
                lien: CheminDuSite.onglet("annonces", de: route(CheminDuSite.pageCommunaute)),
                auteur: $0.auteur, detail: $0.description)
        }
    }
}
