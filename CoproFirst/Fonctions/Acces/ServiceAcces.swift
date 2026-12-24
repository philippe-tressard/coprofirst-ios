// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// Ce que « Mes lots & accès » demande à une installation (#13). Réalisé par
/// `ServiceAPI` (client généré) et `ServiceSimule`, dans ce dossier — `Session/` ne
/// grossit pas (décision de coordination du 04/11/2026).
///
/// ⚠️ Aucune route n'est écrite ici : chacune est une opération du client généré.
/// Un geste n'est OFFERT qu'au rôle que la route accepte (`DroitsAcces`) ; le serveur
/// reste le seul juge, et un refus s'affiche avec sa phrase (`RefusDuServeur`, Commun/Session).
protocol ServiceAcces: Sendable {
    /// GET /lots/mes-lots : les lots du COMPTE, et seulement eux (jamais ceux d'un voisin).
    func mesLots(_ installation: Installation) async throws -> [LotDuCompte]
    /// GET /bailleur/mon-bail : le bail du locataire, `nil` sans bail.
    func monBail(_ installation: Installation) async throws -> BailDuLocataire?
    /// GET /bailleur/mes-baux (copropriétaire) ou /bailleur/tous-les-baux (conseil).
    func baux(_ installation: Installation, tous: Bool) async throws -> [Bail]
    /// GET /acces/mes-vigiks ou /acces/mes-telecommandes : ce que l'on détient.
    func mesAcces(_ type: TypeAcces, dans installation: Installation) async throws -> [AccesDetenu]
    /// GET /bailleur/mes-acces-recus : ce que le bailleur a confié au locataire.
    func accesRecus(_ installation: Installation) async throws -> [AccesDetenu]
    /// POST /acces/commandes : demander un accès pour un de SES lots.
    func demander(_ demande: DemandeAcces, dans installation: Installation) async throws
    /// POST /acces/declarer-badge : signaler un accès déjà détenu. Rend `import_resolu`.
    func declarer(_ type: TypeAcces, code: String, dans installation: Installation) async throws -> Bool
    /// PATCH /acces/{vigiks|telecommandes}/{id}/perdu.
    func signalerPerdu(_ acces: AccesDetenu, dans installation: Installation) async throws
    /// POST /bailleur/baux/{id}/recuperer-acces : reprendre ce qu'on a confié.
    /// Rend ceux qui sont REVENUS : l'avis suit la réponse (coprofirst#3962, #756).
    func recupererAcces(bail: Int, dans installation: Installation) async throws -> [AccesDetenu]
    /// PUT /acces/{vigik|telecommande}/{id}/personne-exterieure : confier l'accès à une personne
    /// extérieure, ou corriger sa fiche (#720, contrat 3.18.0, derrière sa porte).
    func confier(_ acces: AccesDetenu, a saisie: SaisiePersonneExterieure, dans installation: Installation)
        async throws
    /// DELETE …/personne-exterieure : elle a rendu l'accès, sa fiche s'efface (204).
    func reprendre(_ acces: AccesDetenu, dans installation: Installation) async throws
}

extension Parcours {
    /// Le service de « Mes lots & accès », s'il est réalisé (il l'est par les deux
    /// services de l'app : `ServiceAccesTests` le vérifie).
    var serviceAcces: (any ServiceAcces)? { service as? any ServiceAcces }
}

enum TypeAcces: String, CaseIterable, Sendable, Identifiable {
    case vigik, telecommande
    var id: String { rawValue }
    var libelle: String { LibellesAcces.typeAcces(rawValue) }
}

/// Un lot du compte (`LotRead`, lu dans `/lots/mes-lots`).
struct LotDuCompte: Hashable, Sendable, Identifiable {
    let id: Int
    let numero: String
    var type: String?
    var typeAppartement: String?
    var etage: Int?
    var superficie: Double?
    var batimentNom: String?
    /// Mon lien au lot : `locataire` pour un lot que je LOUE.
    var typeLien: String?
    /// La porte ou la place, ce que le résident dit (« 5 & 6 »).
    var numeroUsage: String?
    var perimetres: [PerimetreDuLot]?
    var alertes: [ConstatDuLot]?
    /// « Appartement – T3 », « 2ème » : les libellés que l'API calcule (#2507).
    var libelleTypeComplet: String?
    var etageLibelle: String?
    /// « Local à vélos » (`nom_courant`) et la mention du règlement (« Remise », `designation_reglement`),
    /// servis depuis le contrat 4.1.0 (#761) ; `nil` d'une installation antérieure.
    var nomCourant: String?
    var designationReglement: String?
    /// « Place 50 (lot 490) » (`nom_du_lot`) : le lot tel que le serveur le nomme partout, dans la langue du
    /// lecteur (#766, coprofirst#3975).
    var nomServi: String?

    var loue: Bool { typeLien == "locataire" }
    /// « Bât. A / Logement 321 (lot 312) », « Place 50 (lot 490) » pour un lot sans bâtiment (`lotSitue` du
    /// site, `nom-lot.ts`) : partout où l'app nomme un lot, jamais recomposé depuis `numero`. « Lot 12 » quand
    /// la résidence ne sert pas le nom.
    var intitule: String {
        let nom = nomServi?.nulSiVide ?? TextesAcces.lot(numero)
        return batimentNom?.nulSiVide.map { "\($0) / \(nom)" } ?? nom
    }

    /// Dans une liste à cocher, sa taille suit son nom (`lotsACocher` du site) : « … · T3 ».
    var aCocher: String {
        [intitule, typeAppartement?.nulSiVide].compactMap { $0 }.joined(separator: Separateur.point)
    }

    func perimetres(_ relation: String) -> String? {
        let libelles = (perimetres ?? []).filter { $0.relation == relation }.map(\.libelle)
        return libelles.isEmpty ? nil : libelles.joined(separator: ", ")
    }
}

struct PerimetreDuLot: Hashable, Sendable {
    let libelle: String
    let relation: String
}

/// Ce que le propriétaire doit savoir de son lot (`Constat`) ; aussi un écart du parc des
/// accès, que le conseil lit dans Badges & télécommandes (#3702).
struct ConstatDuLot: Hashable, Sendable {
    let code: String
    let gravite: String
    let message: String
    /// Les lots que le constat cite (`lots`, servi).
    var lots: [String] = []
    /// Ce qu'il cite sans lot, rédigé par le serveur (« télécommande TC-0003 ») : `objets`
    /// (contrat 3.15.0, #691, au plancher depuis v3.158.1, #686).
    var objets: [String] = []
}

/// Un badge ou une télécommande (`AccesPorteur` ou `AccesOut`).
struct AccesDetenu: Hashable, Sendable, Identifiable {
    let id: Int
    let code: String
    var statut: String
    /// `vigik` ou `telecommande` — celui de la route qui l'a servi (`AccesPorteur` ne le
    /// porte pas), ou celui de `AccesOut`.
    var type: String
    var chezLocataire: Bool?
    var bailId: Int?
    var lotId: Int?
    /// La personne extérieure qui l'a en main (`personne_exterieure`, contrat 3.18.0, #720) —
    /// servie au conseil et aux copropriétaires du lot seulement.
    var personneExterieure: PersonneExterieure?
    /// Le lecteur peut-il la confier ou la reprendre ? Le prédicat SERVI (`peut_confier`).
    var peutConfier = false
    /// Le lot qu'il ouvre, nommé par le serveur (`lot_libelle`, « Logement 21 (lot 15) ») — au plancher.
    var lotLibelle: String?
    /// La note que le conseil syndical écrit POUR l'occupant (`note_occupant`, contrat 3.27.0,
    /// coprofirst#3849), blancs retirés. Jamais le `commentaire` du conseil, qui reste à lui seul.
    var noteOccupant: String?
    /// La dernière modification (`modifie_le`, contrat 3.27.0), sans son auteur : il reste au conseil.
    var modifieLe: Date?

    /// « Confier », « Modifier la personne », « Reprendre » s'offrent-ils ? Ce que le serveur
    /// permet (`peut_confier`), sur un accès qu'on a en main — ni perdu, ni chez le locataire
    /// (`confiable` de `MesAcces.svelte`) —, et derrière la porte de la route.
    func confiable(dans installation: Installation) -> Bool {
        peutConfier && statut != "perdu" && chezLocataire != true && installation.sert(.personneExterieure)
    }
}

/// Un bail (`BailOut`).
struct Bail: Hashable, Sendable, Identifiable {
    let id: Int
    let lotId: Int
    var statut: String
    var locataireId: Int?
    var locatairePrenom: String?
    var locataireNom: String?
    var locataireEmail: String?
    var locataireTelephone: String?
    var dateEntree: String
    /// Faux : personne ne connaît la date, `dateEntree` porte le jour de la SAISIE (`date_entree_connue`,
    /// contrat 3.41.0, #756) — elle se lit par `EntreeDuBail`.
    var entreeConnue = true
    var dateSortiePrevue: String?
    var dateSortieReelle: String?
    var notes: String?
    var objets: [ObjetRemis]
    /// `locataire_nom_affiche` servi (contrat 1.25.0, #135).
    var locataireNomServi: String?
    /// La PERSONNE du locataire (`locataire_cle`, contrat 3.36.0, #754), opaque : ses baux font un bloc.
    var cleServie: String?
    /// Le conseil confie et reprend les badges de ce bail (`acces_par_le_conseil`) — absent : non.
    var accesParLeConseil = false
    /// La personne a déjà son message de bienvenue, du conseil ou le sien (`bienvenue_publiee`, contrat
    /// 3.38.0, #760) ; `nil` : la résidence ne le dit pas, et le geste se tait.
    var bienvenuePubliee: Bool?
    /// La personne est entrée depuis deux mois ou plus (`arrivee_ancienne`, contrat 4.4.0, #768) — absent : non.
    var arriveeAncienne = false

    /// `bailEnCours`, `front/src/lib/bail.ts`. Un statut que l'app ne connaît pas (#444) reste
    /// avec les baux en cours : il ne sort ni des lots loués ni de la vue par locataire (#450).
    var enCours: Bool { Self.enCours(statut) }
    static func enCours(_ statut: String) -> Bool {
        statut == "actif" || statut == "en_cours_sortie"
            || Components.Schemas.StatutBail.Connue(rawValue: statut) == nil
    }
    var termine: Bool { statut == "termine" }
    var nomLocataire: String {
        FormatsDuSite.nom(servi: locataireNomServi)
    }
    /// Le regroupement du site (`parPersonne`) : la clé servie ; d'une installation antérieure, un même
    /// compte, ou ce bail seul (`ext_<id>`).
    var cleLocataire: String { cleServie ?? locataireId.map { "\($0)" } ?? "ext_\(id)" }
}

extension [Bail] {
    /// Les baux en cours et les terminés : les deux sous-onglets d'un écran de baux, Mes lots comme
    /// l'Espace CS (`bauxParEtat` du site, coprofirst#3918).
    var enCours: [Bail] { filter(\.enCours) }
    var termines: [Bail] { filter(\.termine) }
}

/// Un objet remis au locataire (`ObjetOut`).
struct ObjetRemis: Hashable, Sendable, Identifiable {
    let id: Int
    var type: String
    var libelle: String
    var quantite: Int
    var reference: String?
    var statut: String
    var remisLe: String?
    var renduLe: String?
}

/// Le bail vu du locataire (`BailLocataireOut`).
struct BailDuLocataire: Hashable, Sendable {
    let id: Int
    var statut: String
    var lotBatimentNom: String?
    var lotNumero: String?
    /// Le nom du lot (`lot_nom`, contrat 4.4.0, #766) ; `nil` d'une installation antérieure.
    var lotNom: String?
    var lotType: String?
    var lotTypeAppartement: String?
    var lotEtage: Int?
    var lotSuperficie: Double?
    var dateEntree: String
    /// `date_entree_connue`, comme d'un bail lu par son bailleur (`Bail.entreeConnue`).
    var entreeConnue = true
    var dateSortiePrevue: String?
    var bailleurPrenom: String
    var bailleurNom: String
    var bailleurEmail: String?
    var bailleurTelephone: String?
    /// L'étage du lot en clair (« 2ème »), tel que le serveur le sert (`lot_etage_libelle`,
    /// contrat 1.21.0, #127) ; facultatif au contrat : non servi, le nombre.
    var lotEtageLibelle: String?
    /// `bailleur_nom_affiche` servi (contrat 1.25.0, #135).
    var bailleurNomServi: String?

    var nomBailleur: String { FormatsDuSite.nom(servi: bailleurNomServi) }
}

/// Une demande d'accès (`CommandeAccesCreate`).
struct DemandeAcces: Hashable, Sendable {
    var type: TypeAcces = .vigik
    var lotId: Int?
    var quantite = 1
    var motif = ""
}
