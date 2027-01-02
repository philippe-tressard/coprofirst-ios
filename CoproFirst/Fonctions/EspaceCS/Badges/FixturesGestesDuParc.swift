// SPDX-FileCopyrightText: 2027 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

#if DEBUG
/// Ce que l'API simulée sert à la feuille d'un accès (#943) : ce que chaque type peut ouvrir — la route rend un
/// objet par type, chacun jugé ici par son schéma — et ce que les lots d'un porteur justifient. Tout est inventé.
enum FixturesGestesDuParc {
    typealias Reponse = ReponseSimulee

    /// GET /acces/admin/choix-acces, `vigik` : la copropriété, chaque bâtiment, puis l'accès fixe.
    static let choixVigik = #"""
        {"codes": ["copropriete", "bat_a", "bat_b", "jardin"], "suit_le_lot": true}
        """#

    /// GET /acces/admin/choix-acces, `telecommande` : ses accès fixes, et rien d'autre.
    static let choixTelecommande = #"""
        {"codes": ["parking"], "suit_le_lot": false}
        """#

    /// GET /acces/admin/portes-proposees → `[PorteProposee]`.
    static let portes = #"""
        [
          {"code": "bat_b", "raison": "Logement (lot 31)"},
          {"code": "jardin", "raison": "accès fixe des badges"}
        ]
        """#

    static let parSchema: [Reponse] = [
        Reponse(nom: "choixVigik", schema: "ChoixAccesOut", json: choixVigik),
        Reponse(nom: "choixTelecommande", schema: "ChoixAccesOut", json: choixTelecommande),
        Reponse(nom: "portes", schema: "PorteProposee", json: portes),
    ]

    static func ouvertures() throws -> [TypeAcces: OuverturesPermises] {
        func lues(_ json: String) throws -> OuverturesPermises {
            OuverturesPermises(try Relecture.generee(Components.Schemas.ChoixAccesOut.self, json: json))
        }
        return try [.vigik: lues(choixVigik), .telecommande: lues(choixTelecommande)]
    }

    static func portesLues() throws -> [PorteProposee] {
        try Relecture.generee([Components.Schemas.PorteProposee].self, json: portes)
            .map { PorteProposee(code: $0.code, raison: $0.raison) }
    }

    static func lots() throws -> [LotDuParc] {
        LotDuParc.lus(
            try Relecture.generee(Components.Schemas.ResultatRecherche.self, json: FixturesFiches.lots))
    }
}

/// Le faux serveur des gestes : il applique le CORPS reçu comme le vrai (`parc.py`) — absent, rien ne change ; `0`
/// délie ; vide efface —, pour qu'une saisie qui reprendrait un badge à tort le reprenne ici aussi.
extension ServiceSimule: ServiceGestesDuParc {
    func ouverturesPermises(_ installation: Installation) async throws -> [TypeAcces: OuverturesPermises] {
        try await Task.sleep(for: .milliseconds(150))
        return try FixturesGestesDuParc.ouvertures()
    }

    func lotsNommes(_ installation: Installation) async throws -> [LotDuParc] {
        try await Task.sleep(for: .milliseconds(150))
        return try FixturesGestesDuParc.lots()
    }

    func portesProposees(_ demande: DemandeDePortes, dans installation: Installation) async throws -> [PorteProposee] {
        try await Task.sleep(for: .milliseconds(150))
        return try FixturesGestesDuParc.portesLues()
    }

    func enregistrer(_ saisie: SaisieAcces, numero: Int?, dans installation: Installation) async throws -> String {
        let propositions = try await propositionsDAcces(installation)
        let (corps, type, instant) = (saisie.corps, saisie.type, maintenant)
        return try modifierSimule(depuis: FixturesBadgesCS.parcLu) { parc in
            let code = corps.code ?? ""
            guard !code.isEmpty else { throw Self.refusDuParc("Code vide") }
            guard !parc.contains(where: { $0.type == type && $0.code == code && $0.numero != numero }) else {
                throw Self.refusDuParc("\(type.libelle) \(code) déjà enregistré")
            }
            if let dossier = corps.ticketNumero, !Self.dossiersConnus.contains(dossier) {
                throw Self.refusDuParc("Aucun ticket ne porte le numéro \(dossier)")
            }
            let rang = numero.flatMap { numero in parc.firstIndex { $0.type == type && $0.numero == numero } }
            guard numero == nil || rang != nil else { throw ErreurService.depuisLecture(404) }
            var acces =
                rang.map { parc[$0] }
                ?? AccesDuParc(
                    type: type, numero: (parc.map(\.numero).max() ?? 0) + 1, code: code, porteurNom: "", porteurRang: 0,
                    statut: "actif", chezLocataire: false)
            acces.appliquer(corps, selon: propositions, parmi: parc)
            acces.modifieLe = instant
            if let rang { parc[rang] = acces } else { parc.append(acces) }
            return acces.porteurCle
        }
    }

    func supprimer(_ acces: AccesDuParc, dans installation: Installation) async throws {
        try await Task.sleep(for: .milliseconds(200))
        try modifierSimule(depuis: FixturesBadgesCS.parcLu) { parc in
            guard let rang = parc.firstIndex(where: { $0.id == acces.id }) else {
                throw ErreurService.depuisLecture(404)
            }
            parc.remove(at: rang)
        }
    }

    func classeur(_ type: TypeAcces, dans installation: Installation) async throws -> URL {
        try await document(0, nom: "\(type.rawValue).pdf", dans: installation)
    }

    /// Les dossiers que la résidence simulée connaît.
    private static var dossiersConnus: Set<String> { ["TK-241422"] }

    private static func refusDuParc(_ phrase: String) -> ErreurService { .refus(.init(phrase: phrase)) }
}

extension AccesDuParc {
    fileprivate mutating func appliquer(
        _ corps: Components.Schemas.AccesAdminBody, selon lus: PropositionsAcces, parmi parc: [AccesDuParc]
    ) {
        func lie(_ envoye: Int?, _ avant: Int?) -> Int? { envoye.map { $0 == 0 ? nil : $0 } ?? avant }
        code = corps.code ?? code
        prestataireId = lie(corps.prestataireId, prestataireId)
        lotId = lie(corps.lotId, lotId)
        porteurId = lie(corps.porteurId, porteurId)
        // Le locataire de CE bail l'a en main, son compte avec ; `0` le lui reprend, et son compte part avec lui.
        if let envoye = corps.bailId {
            let chez = lus.baux.first { $0.id == envoye }
            if envoye == 0, chezLocataire, corps.porteurId == nil { porteurId = nil }
            bailId = envoye == 0 ? nil : envoye
            chezLocataire = envoye != 0
            locataireNom = chez?.nomLocataire ?? (envoye == 0 ? nil : locataireNom)
            if let chez { porteurId = chez.locataireId }
        }
        if let confie = corps.personneExterieure {
            personneExterieure = .init(
                id: 90, fonction: confie.fonction, nom: confie.nom, telephone: confie.telephone,
                courriel: confie.courriel)
            porteurId = nil
        } else if corps.sansPersonneExterieure == true {
            personneExterieure = nil
        }
        statut = corps.statut?.brute ?? statut
        exceptionCS = corps.exceptionCs ?? exceptionCS
        if let texte = corps.commentaire { commentaire = texte.nulSiVide }
        if let texte = corps.noteOccupant { noteOccupant = texte.nulSiVide }
        if let codes = corps.perimetreCible {
            perimetreCible = codes
            perimetreLibelle = codes.filter { $0 != lus.arbre.defaut?.code }
                .map { lus.arbre.noeud($0)?.libelleCourt ?? lus.nom($0) }.joined(separator: ", ")
        }
        if lotId == nil { lotLibelle = nil } else if let nom = lotId.flatMap(lus.nomDuLot) { lotLibelle = nom }
        nommerLePorteur(selon: lus, parmi: parc)
    }

    /// Le porteur affiché, sa clé et son rang, comme le serveur les compose : ceux d'un accès voisin au même
    /// porteur d'abord, sinon les noms des listes.
    private mutating func nommerLePorteur(selon lus: PropositionsAcces, parmi parc: [AccesDuParc]) {
        let (avant, nomAvant) = (porteurCle, porteurNom)
        let dernier = parc.map(\.porteurRang).max() ?? 0
        let lot = lus.lots.first { $0.id == lotId }
        var nom: String?
        if let id = prestataireId {
            porteurCle = "prestataire:\(id)"  // langue : interne
            nom = lus.detenteurs.prestataires.first { $0.id == id }?.nom
        } else if let id = porteurId {
            porteurCle = "compte:\(id)"  // langue : interne
            nom = lus.detenteurs.comptes.first { $0.id == id }?.nom
        } else if personneExterieure == nil, let proprietaire = lot?.coproprietaire {
            porteurCle = "fichier:\(proprietaire)"  // langue : interne
            nom = proprietaire
        } else {
            porteurCle = lotId == nil ? "stock" : "inconnu"  // langue : interne
            nom = lotId == nil ? "En stock" : FormatsDuSite.tiret
        }
        porteurSansCompte = porteurCle.hasPrefix("fichier:")
        let voisin = parc.first { $0.porteurCle == porteurCle }
        porteurNom = voisin?.porteurNom ?? nom ?? (avant == porteurCle ? nomAvant : FormatsDuSite.tiret)
        porteurRang = voisin?.porteurRang ?? (lotId == nil && porteurId == nil && prestataireId == nil ? dernier : 4)
    }
}
#endif
