// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Ce que « Gestion locative » demande de plus au conseil syndical : enregistrer le locataire
/// qui emménage, corriger ou terminer un bail, qu'il ait un bailleur inscrit ou non (#723,
/// coprofirst#3778). Les routes `/bailleur/arrivants*` sont servies au contrat 3.19.0 (v4.9.0),
/// au-dessus du plancher : `VersionContrat.arrivants` ouvre la porte, et le geste n'est offert
/// qu'au conseil (`DroitsAcces.conseil`) — le serveur reste le juge (`require_cs_or_admin`).
///
/// Réalisé par `ServiceAPI` et `ServiceSimule`, dans ce dossier.
protocol ServiceArrivants: Sendable {
    /// GET /bailleur/baux-du-conseil : TOUS les baux, ceux sans bailleur compris, tous statuts.
    func bauxDuConseil(_ installation: Installation) async throws -> [Bail]
    /// GET /lots/admin/tous : tous les lots de la résidence, où un arrivant s'enregistre.
    func tousLesLots(_ installation: Installation) async throws -> [LotDuCompte]
    /// POST /bailleur/arrivants : un bail par lot ; les baux en cours qu'il remplace sont terminés.
    func enregistrer(_ arrivant: SaisieArrivant, dans installation: Installation) async throws -> [Bail]
    /// PATCH /bailleur/arrivants/{bail_id} : corriger le locataire d'un bail.
    func corriger(bail: Int, _ correction: CorrectionBail, dans installation: Installation) async throws
    /// POST /bailleur/arrivants/{bail_id}/terminer : `jour` (AAAA-MM-JJ), sinon le serveur prend aujourd'hui.
    func terminer(bail: Int, le jour: String?, dans installation: Installation) async throws
}

extension Parcours {
    /// Le service des arrivants, s'il est réalisé (les deux services de l'app le sont).
    var serviceArrivants: (any ServiceArrivants)? { service as? any ServiceArrivants }
}

/// Le locataire qui vient d'emménager, tel que le conseil le saisit (`ArrivantCreate`). Un nom, ou
/// le compte d'un locataire déjà inscrit — l'app ne cherche pas de compte : le serveur rattache
/// seul celui qui répond au courriel saisi (`_compte_du_courriel`).
struct SaisieArrivant: Hashable, Sendable {
    /// Les lots du locataire : l'appartement, sa cave, son parking — un bail par lot.
    var lotIds: Set<Int> = []
    var prenom = ""
    var nom = ""
    var courriel = ""
    var telephone = ""
    var entree = Date.now
    var avecSortiePrevue = false
    var sortiePrevue = Date.now

    /// Ce qui manque pour partir : au moins un lot et le nom du locataire (`refusBailNeuf` du site).
    var incomplete: Bool { lotIds.isEmpty || nom.nulSiVide == nil }

    /// Les champs vides s'envoient `nil`, jamais `""`.
    var envoye: Envoye {
        Envoye(
            lotIds: lotIds.sorted(), prenom: prenom.nulSiVide, nom: nom.nulSiVide, courriel: courriel.nulSiVide,
            telephone: telephone.nulSiVide, entree: FormatsDuSite.jourISO(entree),
            sortiePrevue: avecSortiePrevue ? FormatsDuSite.jourISO(sortiePrevue) : nil)
    }

    struct Envoye: Equatable, Sendable {
        let lotIds: [Int]
        let prenom: String?
        let nom: String?
        let courriel: String?
        let telephone: String?
        let entree: String
        let sortiePrevue: String?
    }
}

/// La correction d'un bail (`BailUpdate`) : le locataire saisi à la main, et sa sortie prévue. Le
/// locataire d'un compte se lit de son compte : ses coordonnées ne se corrigent pas ici. Les notes
/// (du texte riche sur le site) et la date d'entrée restent au site.
struct CorrectionBail: Hashable, Sendable {
    var parUnCompte: Bool
    var prenom: String
    var nom: String
    var courriel: String
    var telephone: String
    var avecSortiePrevue: Bool
    var sortiePrevue: Date

    init(_ bail: Bail) {
        parUnCompte = bail.locataireId != nil
        prenom = bail.locatairePrenom ?? ""
        nom = bail.locataireNom ?? ""
        courriel = bail.locataireEmail ?? ""
        telephone = bail.locataireTelephone ?? ""
        avecSortiePrevue = bail.dateSortiePrevue != nil
        sortiePrevue = FormatsDuSite.lire(bail.dateSortiePrevue) ?? .now
    }

    /// Sans compte, le nom reste exigé : un bail sans locataire nommé n'a plus rien à dire.
    var incomplete: Bool { !parUnCompte && nom.nulSiVide == nil }

    var envoyee: Envoyee {
        Envoyee(
            coordonnees: parUnCompte
                ? nil
                : .init(
                    prenom: prenom.nulSiVide, nom: nom.nulSiVide, courriel: courriel.nulSiVide,
                    telephone: telephone.nulSiVide),
            sortiePrevue: avecSortiePrevue ? FormatsDuSite.jourISO(sortiePrevue) : nil)
    }

    /// Ce qui part : `sortiePrevue` s'envoie toujours, `null` compris — décocher la date l'efface.
    struct Envoyee: Equatable, Sendable {
        let coordonnees: CoordonneesDuBail?
        let sortiePrevue: String?
    }
}

/// Le locataire saisi à la main d'un bail, tel qu'il part (champs vides : `nil`).
struct CoordonneesDuBail: Equatable, Sendable {
    let prenom: String?
    let nom: String?
    let courriel: String?
    let telephone: String?
}
