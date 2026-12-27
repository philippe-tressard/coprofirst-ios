// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI

/// L'arrivée ou l'achat qu'une personne déclare (coprofirst#4130, #837), telle que le serveur la rend — à elle
/// (`ArriveeLue`) ou au conseil (`ArriveeDuConseil`, qui y ajoute les lots suggérés, ceux de la société et la
/// version). Une réponse absente reste « non précisé » : jamais une réponse supposée.
struct ArriveeDeclaree: Hashable, Sendable {
    var renseignee = false
    /// Le conseil a traité la déclaration.
    var traitee = false
    var emmenage: Bool?
    var achat: Bool?
    /// AAAA-MM-JJ : la date de l'achat, ou le début du bail.
    var date: String?
    var ancien: String?
    var aPlusieurs: Bool?
    var interphone: String?
    var societe: String?
    /// Un lot est déjà rattaché : l'ancien copropriétaire ne se demande plus.
    var ancienInutile = false
    /// La démarche d'arrivée est envoyée : le nom de l'interphone est dans son dossier.
    var interphoneInutile = false
    var biens: [BienDeclare] = []
    /// Les lots que le fichier du syndic met au nom de la société, proposés au conseil seul.
    var lotsDeSociete: [LotDeSociete] = []
    /// Ce que le conseil renvoie pour compléter : le serveur refuse si la personne a répondu depuis.
    var version = ""
}

/// La feuille s'ouvre sur les réponses lues.
extension ArriveeDeclaree: Identifiable {
    var id: Self { self }
}

struct BienDeclare: Hashable, Sendable, Identifiable {
    let id: Int
    /// Le code servi : une nature que l'app ne connaît pas reste lisible (`nom`).
    var nature: String
    var numero: String?
    var traite = false
    /// Les lots que ce bien pourrait être, au conseil seul.
    var lots: [LotSuggere] = []

    struct LotSuggere: Hashable, Sendable, Identifiable {
        let id: Int
        let nom: String
    }
}

struct LotDeSociete: Hashable, Sendable, Identifiable {
    /// La ligne du fichier des lots.
    let id: Int
    let nomDuLot: String
    let nomDuFichier: String
}

enum NatureDuBien: String, CaseIterable, Sendable {
    case logement, cave, parking
}

extension ArriveeDeclaree {
    init(_ lue: Components.Schemas.ArriveeLue) {
        self.init(
            renseignee: lue.renseignee ?? false, traitee: lue.traitee ?? false, emmenage: lue.emmenage,
            achat: lue.achat, date: lue.dateArrivee, ancien: lue.ancienCoproprietaire,
            aPlusieurs: lue.achatAPlusieurs, interphone: lue.nomInterphone, societe: lue.societe,
            ancienInutile: lue.ancienInutile ?? false, interphoneInutile: lue.interphoneInutile ?? false,
            biens: (lue.biens ?? []).map {
                BienDeclare(id: $0.id, nature: $0.nature, numero: $0.numero, traite: $0.traite)
            })
    }

    init(_ lue: Components.Schemas.ArriveeDuConseil) {
        self.init(
            renseignee: lue.renseignee ?? false, traitee: lue.traitee ?? false, emmenage: lue.emmenage,
            achat: lue.achat, date: lue.dateArrivee, ancien: lue.ancienCoproprietaire,
            aPlusieurs: lue.achatAPlusieurs, interphone: lue.nomInterphone, societe: lue.societe,
            ancienInutile: lue.ancienInutile ?? false, interphoneInutile: lue.interphoneInutile ?? false,
            biens: (lue.biens ?? []).map { bien in
                BienDeclare(
                    id: bien.id, nature: bien.nature, numero: bien.numero, traite: bien.traite,
                    lots: (bien.lots ?? []).map { .init(id: $0.id, nom: $0.nomDuLot) })
            },
            lotsDeSociete: (lue.lignesDeLaSociete ?? []).map {
                LotDeSociete(id: $0.importId, nomDuLot: $0.nomDuLot, nomDuFichier: $0.nomDuFichier)
            },
            version: lue.version ?? "")
    }
}
