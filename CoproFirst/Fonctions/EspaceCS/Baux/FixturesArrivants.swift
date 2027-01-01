// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

#if DEBUG
/// Les réponses du serveur que l'API simulée sert pour les arrivants du conseil (#723, contrat 3.19.0) :
/// du JSON à la forme EXACTE des routes, lu par les types générés puis par le MÊME branchement que le
/// service réel, et confronté au schéma de sa route par `scripts/verifier-fixtures.py` (`parSchema`).
///
/// Tout est inventé : aucun nom de personne, des numéros de la plage réservée à la fiction (01 99 00 …),
/// des adresses `example.com`.
enum FixturesArrivants {
    typealias Reponse = ReponseSimulee

    /// GET /bailleur/baux-du-conseil → `[BailArrivantOut]` : ici les baux SANS bailleur ; le conseil
    /// lit aussi ceux de `FixturesAcces.baux`, qui ont leur bailleur. Les deux sont d'UNE personne sans
    /// compte (#754) : le conseil décide des badges du premier, le lot du second a ses copropriétaires.
    static let sansBailleur = #"""
        [
          {"id": 5, "lot_id": 450, "bailleur_id": null, "locataire_id": null, "locataire_nom": "du lot 450",
           "locataire_prenom": "Arrivant", "locataire_email": "arrivant.450@example.com",
           "locataire_nom_affiche": "Arrivant DU LOT 450", "locataire_telephone": "01 99 00 00 45",
           "date_entree": "2026-12-01", "date_entree_connue": true, "date_sortie_prevue": null,
           "date_sortie_reelle": null, "statut": "actif", "notes": null, "cree_le": "2026-12-01T10:00:00Z",
           "mis_a_jour_le": "2026-12-01T10:00:00Z",
           "objets": [], "locataire_cle": "nom:arrivant du lot 450", "acces_par_le_conseil": true,
           "bienvenue_publiee": false, "arrivee_ancienne": false},
          {"id": 6, "lot_id": 15, "bailleur_id": null, "locataire_id": null, "locataire_nom": "du lot 450",
           "locataire_prenom": "Arrivant", "locataire_email": "arrivant.450@example.com",
           "locataire_nom_affiche": "Arrivant DU LOT 450", "locataire_telephone": "01 99 00 00 45",
           "date_entree": "2026-12-03", "date_entree_connue": false, "date_sortie_prevue": "2027-11-30",
           "date_sortie_reelle": null, "statut": "actif", "notes": null, "cree_le": "2026-12-01T10:05:00Z",
           "mis_a_jour_le": "2026-12-01T10:05:00Z",
           "objets": [], "locataire_cle": "nom:arrivant du lot 450", "acces_par_le_conseil": false,
           "bienvenue_publiee": false, "arrivee_ancienne": false}
        ]
        """#

    /// GET /lots/admin/tous → `[LotRead]` : ceux de la résidence que le compte ne détient pas.
    static let autresLots = #"""
        [
          {"id": 31, "numero": "31", "type": "appartement", "type_appartement": "T2", "etage": 3,
           "superficie": 41.0, "batiment_id": 2, "batiment_nom": "Bât. B", "libelle_type": "Appartement",
           "libelle_type_complet": "Appartement – T2", "libelle_nature": "Logement",
           "nom_du_lot": "Logement (lot 31)", "etage_libelle": "3ème", "perimetres": [], "alertes": []},
          {"id": 32, "numero": "32", "type": "appartement", "type_appartement": "T4", "etage": 3,
           "superficie": 88.5, "batiment_id": 2, "batiment_nom": "Bât. B", "libelle_type": "Appartement",
           "libelle_type_complet": "Appartement – T4", "libelle_nature": "Logement",
           "nom_du_lot": "Logement (lot 32)", "etage_libelle": "3ème", "perimetres": [], "alertes": []}
        ]
        """#

    /// La personne du locataire et le geste du conseil sur ses badges, au-dessus du plancher (contrat
    /// 3.36.0, coprofirst#3934, #3936, #754).
    static let auDessus = AuDessusDuPlancher(
        schema: "BailArrivantOut", champs: ["locataire_cle", "acces_par_le_conseil"], contrat: "3.36.0")

    /// La personne a déjà son message de bienvenue (contrat 3.38.0, coprofirst#3935, #760).
    static let bienvenueAuDessus = AuDessusDuPlancher(
        schema: "BailArrivantOut", champs: ["bienvenue_publiee"], contrat: "3.38.0")

    /// Faux, personne ne connaît la date d'entrée : `date_entree` est celle de la saisie (contrat 3.41.0,
    /// coprofirst#3956, #756).
    static let entreeAuDessus = AuDessusDuPlancher(
        schema: "BailArrivantOut", champs: ["date_entree_connue"], contrat: "3.41.0")

    /// Entrée depuis deux mois ou plus, la personne n'est plus à accueillir (contrat 4.4.0, coprofirst#3973,
    /// #768).
    static let arriveeAuDessus = AuDessusDuPlancher(
        schema: "BailArrivantOut", champs: ["arrivee_ancienne"], contrat: "4.4.0")

    /// Qui loue chaque bail, comme le serveur le dit au conseil depuis le contrat 4.46.0 (#906), par numéro de
    /// bail : deux bailleurs pour la personne des arrivants, un pour le 3, aucun de connu pour le 4.
    static let bailleurs = [3: "Camille EXEMPLE", 4: "", 5: "Sacha EXEMPLE", 6: "Dominique EXEMPLE"]

    static let parSchema: [Reponse] = [
        Reponse(nom: "arrivantsSansBailleur", schema: "BailArrivantOut", json: sansBailleur),
        Reponse(nom: "autresLots", schema: "LotRead", json: autresLots),
    ]

    /// Lus comme le client généré les lit, branchés comme le service réel.
    static func sansBailleurLus() throws -> [Bail] {
        let servis = try FixturesAcces.lire([Components.Schemas.BailArrivantOut].self, sansBailleur)
        return Bail.lus(servis, corps: Data(sansBailleur.utf8))
    }

    /// Tous les lots : ceux du compte, puis les autres.
    static func tousLesLots() throws -> [LotDuCompte] {
        try FixturesAcces.lots() + FixturesAcces.lots(autresLots)
    }
}

/// Les baux simulés du conseil : ceux de `FixturesAcces`, les arrivants sans bailleur de `FixturesArrivants`,
/// puis ce que les gestes changent. La route du bailleur ne sert JAMAIS un bail sans bailleur
/// (`/bailleur/mes-baux`) : `bailleur()` le tait, `conseil()` le rend.
final class BauxSimules: @unchecked Sendable {
    static let partage = BauxSimules()
    private let verrou = NSLock()
    private var baux: [Bail]?
    private var sansBailleur: Set<Int> = []

    private func charges() throws -> [Bail] {
        if let baux { return baux }
        // La route du conseil dit de chaque bail si sa personne est accueillie ; celle du bailleur le tait.
        let bailleurs = try FixturesAcces.bauxLus().map { bail in
            var lu = bail
            lu.bienvenuePubliee = false
            // Ceux des bailleurs sont entrés de longue date, sauf date inconnue : comme le serveur le dit.
            lu.arriveeAncienne = bail.entreeConnue
            return lu
        }
        let orphelins = try FixturesArrivants.sansBailleurLus()
        sansBailleur = Set(orphelins.map(\.id))
        baux = orphelins + bailleurs
        return orphelins + bailleurs
    }

    func bailleur() throws -> [Bail] {
        try verrou.withLock {
            try charges().filter { !sansBailleur.contains($0.id) }.map { bail in
                var lu = bail
                lu.bienvenuePubliee = nil
                lu.arriveeAncienne = false
                return lu
            }
        }
    }

    func conseil() throws -> [Bail] { try verrou.withLock { try charges() } }

    /// Un bail par lot ; les baux en cours du lot sont terminés à la date d'entrée (le remplacement du serveur).
    /// `inscrit` : le locataire qui a un compte, dont le serveur lit le nom.
    func enregistrer(_ arrivant: SaisieArrivant.Envoye, inscrit: CompteLocataire? = nil) throws -> [Bail] {
        guard !arrivant.lotIds.isEmpty, arrivant.nom != nil || inscrit != nil else {
            throw ErreurService.inattendue(422)
        }
        return try verrou.withLock {
            var liste = try charges()
            var crees: [Bail] = []
            var prochain = (liste.map(\.id).max() ?? 0) + 1
            // Date inconnue : le serveur date le bail du jour, et dit qu'il ne la connaît pas.
            let entree = arrivant.entree ?? FormatsDuSite.jourISO(.now)
            for lot in arrivant.lotIds {
                for rang in liste.indices where liste[rang].lotId == lot && liste[rang].enCours {
                    liste[rang].statut = "termine"
                    liste[rang].dateSortieReelle = entree
                }
                let nom = arrivant.nom ?? ""
                var neuf = Bail(
                    id: prochain, lotId: lot, statut: "actif", locataireId: inscrit?.id,
                    locatairePrenom: arrivant.prenom, locataireNom: nom, locataireEmail: arrivant.courriel,
                    locataireTelephone: arrivant.telephone,
                    dateEntree: entree, dateSortiePrevue: arrivant.sortiePrevue, dateSortieReelle: nil,
                    notes: nil, objets: [],
                    locataireNomServi: inscrit?.nom
                        ?? [arrivant.prenom, nom.uppercased()].compactMap { $0 }.joined(separator: " "))
                neuf.entreeConnue = arrivant.entree != nil
                neuf.poserLaCle()
                neuf.accesParLeConseil = true
                neuf.bienvenuePubliee = liste.accueillie(neuf)
                prochain += 1
                crees.append(neuf)
                sansBailleur.insert(neuf.id)
            }
            baux = crees + liste
            return crees
        }
    }

    func corriger(bail: Int, _ correction: CorrectionBail.Envoyee) throws {
        try verrou.withLock {
            var liste = try charges()
            guard let rang = liste.firstIndex(where: { $0.id == bail }) else { throw ErreurService.introuvable }
            if let coordonnees = correction.coordonnees {
                liste[rang].locatairePrenom = coordonnees.prenom
                liste[rang].locataireNom = coordonnees.nom
                liste[rang].locataireEmail = coordonnees.courriel
                liste[rang].locataireTelephone = coordonnees.telephone
                liste[rang].locataireNomServi = [coordonnees.prenom, coordonnees.nom?.uppercased()]
                    .compactMap { $0 }.joined(separator: " ")
                liste[rang].poserLaCle()
            }
            switch correction.entree {
            case .inchangee: break
            case .inconnue:
                liste[rang].entreeConnue = false
                liste[rang].dateEntree = FormatsDuSite.jourISO(.now)
            case .le(let jour):
                liste[rang].entreeConnue = true
                liste[rang].dateEntree = jour
            }
            if correction.avecLaSortie { liste[rang].dateSortiePrevue = correction.sortiePrevue }
            baux = liste
        }
    }

    /// `gardeAVenir` : la résidence laisse le bail en cours jusqu'à une sortie à venir (contrat 4.23.0).
    /// `aujourdhui` : le jour du faux serveur, que donne qui appelle — l'horloge du service simulé,
    /// jamais celle du poste lue ici (#942).
    @discardableResult
    func terminer(bail: Int, le jour: String?, gardeAVenir: Bool = false, aujourdhui: String) throws -> Bail {
        try verrou.withLock {
            var liste = try charges()
            guard let rang = liste.firstIndex(where: { $0.id == bail }) else { throw ErreurService.introuvable }
            let sortie = jour ?? aujourdhui
            let attend = gardeAVenir && sortie > aujourdhui
            liste[rang].statut = attend ? "en_cours_sortie" : "termine"
            liste[rang].dateSortieReelle = sortie
            baux = liste
            return liste[rang]
        }
    }

    /// Le locataire reste : la sortie à venir s'efface ; sans elle, le refus du serveur, avec sa phrase.
    func annulerSortie(bail: Int, aujourdhui: String) throws {
        try verrou.withLock {
            var liste = try charges()
            guard let rang = liste.firstIndex(where: { $0.id == bail }) else { throw ErreurService.introuvable }
            guard liste[rang].sortieAVenir(apres: aujourdhui) else {
                throw ErreurService.refus(.init(phrase: "Aucune sortie à venir n'est enregistrée sur ce bail"))
            }
            liste[rang].statut = "actif"
            liste[rang].dateSortieReelle = nil
            baux = liste
        }
    }

    /// Une fois par PERSONNE, sur tous ses baux ; le second envoi est refusé, avec la phrase du serveur.
    func accueillir(bail: Int) throws {
        try verrou.withLock {
            var liste = try charges()
            guard let sien = liste.first(where: { $0.id == bail }) else { throw ErreurService.introuvable }
            guard !liste.accueillie(sien) else {
                throw ErreurService.refus(.init(phrase: "Le message de bienvenue de ce locataire a déjà été publié."))
            }
            for rang in liste.indices where liste[rang].cleLocataire == sien.cleLocataire {
                liste[rang].bienvenuePubliee = true
            }
            baux = liste
        }
    }
}

extension [Bail] {
    fileprivate func accueillie(_ bail: Bail) -> Bool {
        contains { $0.cleLocataire == bail.cleLocataire && $0.bienvenuePubliee == true }
    }
}

extension Bail {
    /// La clé qu'un locataire sans compte reçoit du serveur : son nom complet, sans casse ni accents.
    fileprivate mutating func poserLaCle() {
        cleServie = "nom:" + nomLocataire.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }
}

extension ServiceSimule: ServiceArrivants {
    func bauxDuConseil(_ installation: Installation) async throws -> [Bail] {
        try await Task.sleep(for: .milliseconds(300))
        var baux = try BauxSimules.partage.conseil()
        for rang in baux.indices {
            baux[rang].bailleurNomServi = FixturesArrivants.bailleurs[baux[rang].id] ?? ""
        }
        return baux
    }

    func tousLesLots(_ installation: Installation) async throws -> [LotDuCompte] {
        try await Task.sleep(for: .milliseconds(250))
        return try FixturesArrivants.tousLesLots()
    }

    func enregistrer(_ arrivant: SaisieArrivant, dans installation: Installation) async throws -> [Bail] {
        try await Task.sleep(for: .milliseconds(400))
        return try BauxSimules.partage.enregistrer(arrivant.envoye, inscrit: arrivant.compte)
    }

    func corriger(bail: Int, _ correction: CorrectionBail.Envoyee, dans installation: Installation) async throws {
        try await Task.sleep(for: .milliseconds(300))
        try BauxSimules.partage.corriger(bail: bail, correction)
    }

    func terminer(bail: Int, le jour: String?, dans installation: Installation) async throws -> Bail {
        try await Task.sleep(for: .milliseconds(300))
        return try BauxSimules.partage.terminer(
            bail: bail, le: jour, gardeAVenir: installation.sert(.plancher),
            aujourdhui: FormatsDuSite.jourISO(maintenant))
    }

    func accueillir(bail: Int, auGroupe: Bool, dans installation: Installation) async throws -> Bool {
        try await Task.sleep(for: .milliseconds(300))
        try BauxSimules.partage.accueillir(bail: bail)
        return auGroupe
    }
}
#endif
