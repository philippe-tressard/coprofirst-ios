// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Ce que la LISTE des baux cherche, nomme et ouvre (`baux-en-liste.ts` et `ouvertOuSeul` du site,
/// coprofirst#4364) : des règles pures, hors des vues.
enum BauxEnListe {
    typealias Groupe = GroupesDeBaux.Groupe<Bail>

    /// Les personnes qui répondent à la recherche, chacune avec TOUS ses lots : n'en garder que le lot
    /// trouvé ferait croire qu'elle n'en loue qu'un. Un téléphone se cherche comme il est écrit, ou en
    /// chiffres seuls.
    static func chercher(_ groupes: [Groupe], lots: [LotDuCompte], _ recherche: String) -> [Groupe] {
        guard !recherche.trimmingCharacters(in: .whitespaces).isEmpty else { return groupes }
        let lieux = Dictionary(lots.map { ($0.id, $0.intitule) }, uniquingKeysWith: { premier, _ in premier })
        return groupes.filter { groupe in
            Recherche.contientTousLesMots(
                groupe.baux.flatMap { bail in
                    [
                        bail.nomLocataire, bail.bailleurNomServi, lieux[bail.lotId], bail.locataireEmail,
                        bail.locataireTelephone, bail.locataireTelephone?.filter(\.isNumber),
                    ]
                }, recherche)
        }
    }

    /// Les bailleurs de ces baux, chacun une fois, `""` pour celui que personne ne connaît ; vide d'une
    /// résidence qui ne les sert pas.
    static func bailleurs(_ baux: [Bail]) -> [String] {
        baux.compactMap(\.bailleurNomServi).reduce(into: []) { vus, nom in
            if !vus.contains(nom) { vus.append(nom) }
        }
    }

    /// Le ou les bailleurs en une phrase ; `nil` : la résidence ne les sert pas, l'écran se tait. Un nom
    /// qui manque se DIT : une ligne vide se lirait comme un oubli de l'écran.
    static func phraseBailleur(_ baux: [Bail]) -> String? {
        let servis = bailleurs(baux)
        guard !servis.isEmpty else { return nil }
        let noms = servis.filter { !$0.isEmpty }
        switch noms.count {
        case 0: return TextesBauxEnListe.bailleurNonRenseigne
        case 1: return TextesBauxEnListe.bailleur(noms[0])
        default: return TextesBauxEnListe.bailleurs(noms.joined(separator: ", "))
        }
    }
}

/// Le bloc choisi d'un accordéon : jamais touché (le seul de sa liste s'ouvre alors), replié à la main
/// (il ne se rouvre pas), ou celui qu'on a ouvert.
enum Depli<Choix: Hashable & Sendable>: Hashable, Sendable {
    case jamais, replie
    case ouvert(Choix)

    /// L'élément ouvert d'une liste (`ouvertOuSeul` du site) : un choix qui n'y est plus vaut « pas de choix ».
    func ouvertOuSeul<Element>(_ liste: [Element], est: (Element, Choix) -> Bool) -> Element? {
        switch self {
        case .replie: return nil
        case .ouvert(let choix):
            if let choisi = liste.first(where: { est($0, choix) }) { return choisi }
        case .jamais: break
        }
        return liste.count == 1 ? liste.first : nil
    }
}

/// Ce qu'un écran de baux garde de sa liste : la recherche, la section ouverte et, sous chaque personne,
/// son lot ouvert. Une section, et un lot par section, à la fois.
struct PliDesBaux: Hashable, Sendable {
    /// On retient le BAIL, et la clé de sa personne : corriger son nom change la clé, et la section qu'on
    /// corrige ne se referme pas.
    struct Choisi: Hashable, Sendable {
        let bail: Int
        let cle: String
    }

    var recherche = "" {
        didSet { if recherche != oldValue { autreListe() } }
    }
    private(set) var section = Depli<Choisi>.jamais
    private var lotsOuverts: Set<Int> = []
    private var lotsReplies: Set<Int> = []

    /// « Replié à la main » vaut pour la liste qu'on regardait : une autre recherche, un autre sous-onglet,
    /// et la personne seule à répondre s'ouvre de nouveau.
    mutating func autreListe() {
        if section == .replie { section = .jamais }
    }

    /// Les baux affichés : les lots de qui n'y est plus sont oubliés, et le lot unique replié à la main se
    /// rouvre quand la personne revient (le site reconstruit sa section). Restée affichée, rien ne bouge.
    mutating func garder(_ affiches: [Int]) {
        lotsOuverts.formIntersection(affiches)
        lotsReplies.formIntersection(affiches)
    }

    func sectionOuverte(_ groupes: [BauxEnListe.Groupe]) -> String? {
        section.ouvertOuSeul(groupes) { groupe, choisi in
            groupe.cle == choisi.cle || groupe.baux.contains { $0.id == choisi.bail }
        }?.cle
    }

    mutating func basculer(_ groupe: BauxEnListe.Groupe, parmi groupes: [BauxEnListe.Groupe]) {
        section = sectionOuverte(groupes) == groupe.cle
            ? .replie : .ouvert(Choisi(bail: groupe.baux[0].id, cle: groupe.cle))
    }

    /// Le bail qu'on vient d'enregistrer : la recherche se vide et sa section s'ouvre — dans une liste
    /// repliée, rien d'autre ne dirait où il est.
    mutating func montrer(_ bail: Bail) {
        recherche = ""
        section = .ouvert(Choisi(bail: bail.id, cle: bail.cleLocataire))
    }

    func lotOuvert(_ baux: [Bail]) -> Int? {
        if let choisi = baux.first(where: { lotsOuverts.contains($0.id) }) { return choisi.id }
        if baux.count == 1, let seul = baux.first, !lotsReplies.contains(seul.id) { return seul.id }
        return nil
    }

    mutating func basculerLot(_ bail: Int, parmi baux: [Bail]) {
        let etait = lotOuvert(baux) == bail
        for autre in baux { lotsOuverts.remove(autre.id) }
        if etait {
            lotsReplies.insert(bail)
        } else {
            lotsReplies.remove(bail)
            lotsOuverts.insert(bail)
        }
    }
}

/// Les textes de la liste des baux : ceux du site.
enum TextesBauxEnListe {
    static var indication: String { Langue.texte("Locataire, bailleur, lot, e-mail, téléphone") }
    static var aucunResultat: String { Langue.texte("Aucun bail ne correspond à cette recherche.") }
    static var bailleurNonRenseigne: String { Langue.texte("Bailleur non renseigné") }
    static func bailleur(_ nom: String) -> String { Langue.texte("Bailleur : \(nom)") }
    static func bailleurs(_ noms: String) -> String { Langue.texte("Bailleurs : \(noms)") }
    /// Dès deux lots : d'un seul, la section n'a rien à compter.
    static func lots(_ n: Int) -> String { Langue.texte("\(String(n)) lots") }
    static var lot: String { Langue.texte("Lot") }
    static var deplier: String { Langue.texte("Déplie la section") }
    static var replier: String { Langue.texte("Replie la section") }
}
