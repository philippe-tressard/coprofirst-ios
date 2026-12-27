// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI

#if DEBUG
/// Les déclarations de l'installation simulée, à la forme de leurs routes. Toutes les personnes sont inventées.
enum FixturesArrivee {
    typealias Reponse = ReponseSimulee

    /// GET /auth/mon-arrivee : rien n'a encore été répondu.
    static let laMienne = #"""
        {"renseignee": false, "traitee": false, "ancien_inutile": false, "interphone_inutile": false, "biens": []}
        """#

    /// Le compte 501, à valider : un achat en société, dont le fichier des lots connaît deux lots.
    static let compteAValider = #"""
        {"renseignee": true, "traitee": false, "emmenage": true, "achat": true, "date_arrivee": "2026-12-01",
         "ancien_coproprietaire": "Morgan FICTIF", "achat_a_plusieurs": false, "nom_interphone": null,
         "societe": "SCI Exemple", "ancien_inutile": false, "interphone_inutile": false, "version": "1",
         "biens": [{"id": 1, "nature": "logement", "numero": "21", "traite": false, "lots": []},
                   {"id": 2, "nature": "cave", "numero": null, "traite": false, "lots": []}],
         "lignes_de_la_societe": [
            {"import_id": 71, "nom_du_fichier": "SCI EXEMPLE", "nom_du_lot": "Logement 21 (lot 15)"},
            {"import_id": 72, "nom_du_fichier": "SCI EXEMPLE", "nom_du_lot": "Cave (lot 16)"}]}
        """#

    /// La fiche 11, copropriétaire : un achat dont un bien se retrouve et l'autre non.
    static let achat = #"""
        {"renseignee": true, "traitee": false, "emmenage": false, "achat": true, "date_arrivee": "2026-11-20",
         "ancien_coproprietaire": null, "achat_a_plusieurs": true, "nom_interphone": null, "societe": "SCI Exemple",
         "ancien_inutile": false, "interphone_inutile": false, "version": "1",
         "biens": [{"id": 3, "nature": "cave", "numero": "16", "traite": false,
                    "lots": [{"id": 16, "nom_du_lot": "Cave (lot 16)"}]},
                   {"id": 4, "nature": "parking", "numero": null, "traite": false, "lots": []}],
         "lignes_de_la_societe": [
            {"import_id": 73, "nom_du_fichier": "SCI EXEMPLE", "nom_du_lot": "Parking (lot 45)"}]}
        """#

    /// La fiche 12, locataire : son logement se retrouve, le bail se prépare.
    static let emmenagement = #"""
        {"renseignee": true, "traitee": false, "emmenage": true, "achat": null, "date_arrivee": "2026-12-15",
         "ancien_coproprietaire": null, "achat_a_plusieurs": null, "nom_interphone": "FICTIF ESSAI", "societe": null,
         "ancien_inutile": false, "interphone_inutile": false, "version": "1",
         "biens": [{"id": 5, "nature": "logement", "numero": "31", "traite": false,
                    "lots": [{"id": 31, "nom_du_lot": "Logement (lot 31)"}]}],
         "lignes_de_la_societe": []}
        """#

    static let parSchema: [Reponse] = [
        Reponse(nom: "monArrivee", schema: "ArriveeLue", json: laMienne),
        Reponse(nom: "arriveeAValider", schema: "ArriveeDuConseil", json: compteAValider),
        Reponse(nom: "arriveeAchat", schema: "ArriveeDuConseil", json: achat),
        Reponse(nom: "arriveeEmmenagement", schema: "ArriveeDuConseil", json: emmenagement),
    ]

    static func laMienneLue() throws -> ArriveeDeclaree {
        ArriveeDeclaree(try Relecture.generee(Components.Schemas.ArriveeLue.self, json: laMienne))
    }

    static func parCompte() throws -> [Int: ArriveeDeclaree] {
        try [501: compteAValider, 11: achat, 12: emmenagement].mapValues {
            ArriveeDeclaree(try Relecture.generee(Components.Schemas.ArriveeDuConseil.self, json: $0))
        }
    }
}

/// Ce que garde l'installation simulée : ma déclaration, et celles que lit le conseil.
private struct ArriveesSimulees {
    var laMienne: ArriveeDeclaree
    var parCompte: [Int: ArriveeDeclaree]

    static func lues() throws -> ArriveesSimulees {
        try ArriveesSimulees(laMienne: FixturesArrivee.laMienneLue(), parCompte: FixturesArrivee.parCompte())
    }
}

extension ServiceSimule: ServiceArrivee {
    func monArrivee(_ installation: Installation) async throws -> ArriveeDeclaree {
        try modifierSimule(depuis: ArriveesSimulees.lues) { $0.laMienne }
    }

    func repondre(_ envoyee: SaisieArrivee.Envoyee, dans installation: Installation) async throws -> ArriveeDeclaree {
        try await Task.sleep(for: .milliseconds(300))
        return try modifierSimule(depuis: ArriveesSimulees.lues) { arrivees in
            arrivees.laMienne.remplacer(par: envoyee)
            return arrivees.laMienne
        }
    }

    func arrivee(duCompte compte: Int, dans installation: Installation) async throws -> ArriveeDeclaree {
        try modifierSimule(depuis: ArriveesSimulees.lues) { $0.parCompte[compte] ?? ArriveeDeclaree(version: "1") }
    }

    func completer(
        _ envoyee: SaisieArrivee.Envoyee, version: String, duCompte compte: Int, dans installation: Installation
    ) async throws -> ArriveeDeclaree {
        try await changer(compte) { arrivee in
            guard arrivee.version == version else {
                throw ErreurService.refus(.init(phrase: "Cette personne a changé ses réponses : rechargez la page"))
            }
            arrivee.remplacer(par: envoyee)
        }
    }

    func traiter(bien: Int?, duCompte compte: Int, dans installation: Installation) async throws -> ArriveeDeclaree {
        try await changer(compte) { arrivee in
            for rang in arrivee.biens.indices where bien == nil || arrivee.biens[rang].id == bien {
                arrivee.biens[rang].traite = true
            }
            arrivee.traitee = arrivee.biens.allSatisfy(\.traite)
        }
    }

    func confirmer(
        lotsDeSociete lignes: [Int], duCompte compte: Int, dans installation: Installation
    ) async throws -> ArriveeDeclaree {
        try await changer(compte) { arrivee in
            guard Set(lignes).isSubset(of: arrivee.lotsDeSociete.map(\.id)) else {
                throw ErreurService.refus(
                    .init(phrase: "Ces lots ne sont plus proposés pour cette société : relisez-les"))
            }
            arrivee.lotsDeSociete.removeAll { lignes.contains($0.id) }
        }
    }

    private func changer(
        _ compte: Int, _ geste: (inout ArriveeDeclaree) throws -> Void
    ) async throws -> ArriveeDeclaree {
        try await Task.sleep(for: .milliseconds(300))
        return try modifierSimule(depuis: ArriveesSimulees.lues) { arrivees in
            var arrivee = arrivees.parCompte[compte] ?? ArriveeDeclaree(version: "1")
            try geste(&arrivee)
            arrivee.version = String((Int(arrivee.version) ?? 0) + 1)
            arrivees.parCompte[compte] = arrivee
            return arrivee
        }
    }
}

extension ArriveeDeclaree {
    /// Le serveur remplace TOUTES les réponses ; la société seule reste inchangée quand elle ne part pas.
    fileprivate mutating func remplacer(par envoyee: SaisieArrivee.Envoyee) {
        emmenage = envoyee.emmenage
        achat = envoyee.achat
        date = envoyee.date
        ancien = envoyee.ancien
        aPlusieurs = envoyee.aPlusieurs
        interphone = envoyee.interphone
        biens = envoyee.biens.enumerated().map {
            BienDeclare(id: $0.offset + 1, nature: $0.element.nature.rawValue, numero: $0.element.numero)
        }
        if let nouvelle = envoyee.societe {
            societe = nouvelle.nulSiVide
            if societe == nil { lotsDeSociete = [] }
        }
        traitee = false
        renseignee = emmenage != nil || achat != nil
    }
}
#endif
