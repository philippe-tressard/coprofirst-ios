// SPDX-FileCopyrightText: 2027 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// La saisie d'un accès du parc (`saisie-acces.ts`, #943) : vierge (`init()`), ou reprise de ce que le serveur
/// sert, puis rendue en corps de requête (`corps`). Le détenteur choisi écarte les autres : un badge de
/// prestataire part sans lot ni porteur, un badge de lot délie le prestataire.
///
/// 🔴 C'est ce corps qui donne ou retire un droit d'accès : ouvrir puis enregistrer sans rien toucher ne le
/// reprend à PERSONNE (`SaisieAccesTests`). Il part entier, comme celui du site et de l'app Android, et non
/// réduit à ce qui a changé : une troisième règle divergerait des deux autres.
struct SaisieAcces: Hashable, Sendable {
    /// Qui détient un accès : un lot ou un résident, une personne extérieure, un prestataire — ou personne, il
    /// est en stock (coprofirst#4370).
    enum Detenteur: String, CaseIterable, Identifiable, Sendable {
        case lot, personne, prestataire, stock
        var id: String { rawValue }
    }

    /// Le type dit l'objet : il se choisit à l'enregistrement, et ne se corrige pas.
    var type = TypeAcces.vigik
    var code = ""
    var detenteur = Detenteur.lot
    var lot: Int?
    var porteur: Int?
    /// Le bail dont le LOCATAIRE l'a en main, inscrit ou non — exclusif du porteur (coprofirst#3958).
    var bail: Int?
    /// Il était chez le locataire : le quitter le lui reprend.
    private(set) var avaitBail = false
    var prestataire: Int?
    var personne = SaisiePersonneExterieure()
    /// Une personne extérieure l'avait : la quitter efface sa fiche.
    private(set) var avaitPersonne = false
    /// Ce qu'il ouvre ; vide : « on ne sait pas », jamais « toute la copropriété ».
    var portes: Set<String> = []
    var statut = Components.Schemas.StatutAcces.Connue.actif.rawValue
    var exceptionCS = false
    var commentaire = ""
    var noteOccupant = ""
    /// Le numéro du dossier (TK-…) dont le geste relève.
    var dossier = ""
    /// Un accès que le parc n'a pas encore : rien à délier, et aucun stock où le remettre.
    let nouvel: Bool

    /// « Enregistrer un accès » : actif, à un lot ou à un résident qui restent à dire (`saisieVierge`).
    init() { nouvel = true }

    /// « Corriger l'accès ». Les baux sont requis : sans eux, un badge remis au locataire se lirait « personne de
    /// connu », et l'enregistrer le lui reprendrait.
    init(_ servi: AccesDuParc, baux: [Bail]) {
        nouvel = false
        let chez = Self.bailDuBadge(servi, baux)
        type = servi.type
        code = servi.code
        detenteur =
            switch (servi.prestataireId, servi.personneExterieure) {
            case (.some, _): .prestataire
            case (nil, .some): .personne
            case (nil, nil): servi.lotId == nil && servi.porteurId == nil && chez == nil ? .stock : .lot
            }
        lot = servi.lotId
        porteur = chez == nil ? servi.porteurId : nil
        bail = chez
        avaitBail = servi.bailId != nil || (chez != nil && servi.chezLocataire)
        prestataire = servi.prestataireId
        personne = SaisiePersonneExterieure(servi.personneExterieure)
        avaitPersonne = servi.personneExterieure != nil
        portes = Set(servi.perimetreCible)
        statut = servi.statut
        exceptionCS = servi.exceptionCS
        commentaire = servi.commentaire ?? ""
        noteOccupant = servi.noteOccupant ?? ""
    }

    /// Le bail de qui l'a déjà : le sien, ou — remis sans bail — celui du lot, si l'accès n'est pas au nom d'un
    /// autre compte.
    private static func bailDuBadge(_ servi: AccesDuParc, _ baux: [Bail]) -> Int? {
        if let sien = servi.bailId { return sien }
        guard let lot = servi.lotId else { return nil }
        return baux.first { bail in
            bail.seConfie(lot: lot)
                && (servi.porteurId.map { $0 == bail.locataireId } ?? servi.chezLocataire)
        }?.id
    }

    /// Qui peut le détenir : on entre au stock par « Ajouter au stock », jamais d'ici.
    var detenteurs: [Detenteur] { Detenteur.allCases.filter { !(nouvel && $0 == .stock) } }

    /// Il manque le code, ou ce que demande le détenteur.
    var incomplete: Bool {
        guard !code.net.isEmpty else { return true }
        return switch detenteur {
        case .stock: false
        case .prestataire: prestataire == nil
        case .personne: lot == nil || personne.incomplete
        case .lot: lot == nil && porteur == nil
        }
    }
}

/// Qui l'a en main, dans un lot : un bail et un compte peuvent porter le même numéro.
enum EnMain: Hashable, Sendable {
    case personne
    case bail(Int)
    case compte(Int)
}

extension SaisieAcces {
    var enMain: EnMain { bail.map(EnMain.bail) ?? porteur.map(EnMain.compte) ?? .personne }

    /// Ce locataire, ce compte, ou personne de connu. Sans lot choisi, celui du bail devient celui de l'accès.
    mutating func confier(a qui: EnMain, baux: [Bail]) {
        switch qui {
        case .personne: (bail, porteur) = (nil, nil)
        case .compte(let id): (bail, porteur) = (nil, id)
        case .bail(let id): (bail, porteur, lot) = (id, nil, lot ?? baux.first { $0.id == id }?.lotId)
        }
    }

    /// Un autre lot : le locataire de l'ancien ne l'a plus, et un compte locataire du nouveau l'a par son bail.
    mutating func changer(lot nouveau: Int?, baux: [Bail]) {
        lot = nouveau
        guard let nouveau else { return }
        if baux.contains(where: { $0.id == bail && $0.lotId != nouveau }) { bail = nil }
        if let porteur, let sien = locatairesProposes(baux).first(where: { $0.locataireId == porteur }) {
            confier(a: .bail(sien.id), baux: baux)
        }
    }

    /// Ceux du lot choisi, ou de tous les baux en cours ; celui qui l'a déjà y reste, même d'un autre lot.
    func locatairesProposes(_ baux: [Bail]) -> [Bail] { baux.filter { $0.id == bail || $0.seConfie(lot: lot) } }

    /// L'autre type n'ouvre pas les mêmes portes : celles du premier ne le suivent pas.
    mutating func changer(type nouveau: TypeAcces) {
        guard nouveau != type else { return }
        type = nouveau
        portes = []
    }

    /// Une porte touchée : la règle de tout choix de lieux (`ChoixDePerimetres`), à ceci près que rien ne s'y
    /// choisit d'office — vidée, la liste le reste : une télécommande n'ouvre pas « toute la copropriété » — et
    /// qu'ici la rangée est plate : un bâtiment touché remplace ses espaces, au lieu d'en ouvrir la rangée.
    mutating func basculer(_ porte: String, _ arbre: ArbreDesPerimetres) {
        guard porte != arbre.defaut?.code else {
            portes.formSymmetricDifference([porte])
            return
        }
        var choix = ChoixDePerimetres(codes: portes)
        choix.basculer(porte, arbre)
        if choix.codes == portes {
            choix.codes.subtract(choix.espacesRetenus(de: porte, arbre).map(\.code))
            choix.codes.insert(porte)
        }
        portes = choix.codes == Set([arbre.defaut?.code].compactMap { $0 }) ? [] : choix.codes
    }

    /// Ce qui part : à la correction, `0` délie et un texte vide efface (absents, le serveur ne changerait rien) ;
    /// à l'enregistrement, « aucun » est une clé absente — un `0` y nommerait un lot qui n'existe pas. La liste des
    /// portes se dit même vide.
    var corps: Components.Schemas.AccesAdminBody {
        let delie = nouvel ? nil : 0
        let chez = detenteur == .lot ? bail : nil
        let duLot = detenteur == .lot || detenteur == .personne
        let aQui: Int? =
            switch detenteur {
            case .stock: delie
            case .lot where chez == nil: porteur ?? delie
            case .lot, .personne, .prestataire: nil
            }
        let confie = detenteur == .personne ? personne.envoyee : nil
        return .init(
            bailId: chez ?? (avaitBail ? 0 : nil),
            code: code.net,
            commentaire: commentaire.net,
            exceptionCs: exceptionCS,
            lotId: (duLot ? lot : nil) ?? delie,
            noteOccupant: noteOccupant.net,
            perimetreCible: portes.sorted(),
            personneExterieure: confie.map {
                .init(courriel: $0.courriel, fonction: $0.fonction, nom: $0.nom, telephone: $0.telephone)
            },
            porteurId: aQui,
            prestataireId: (detenteur == .prestataire ? prestataire : nil) ?? delie,
            sansPersonneExterieure: avaitPersonne && detenteur != .personne,
            // Un état né après cette version reste celui du serveur.
            statut: .init(connue: statut),
            ticketNumero: dossier.net.isEmpty ? nil : dossier.net)
    }
}

extension Bail {
    /// Le locataire de ce bail peut recevoir l'accès : en cours, nommé, et de ce lot s'il est dit.
    fileprivate func seConfie(lot: Int?) -> Bool {
        enCours && locataireNomServi?.net.isEmpty == false && (lot == nil || lotId == lot)
    }
}

extension String {
    fileprivate var net: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
