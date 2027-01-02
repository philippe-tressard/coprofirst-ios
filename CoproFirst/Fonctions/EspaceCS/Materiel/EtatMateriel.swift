// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Observation

/// Ce qu'il faut pour agir sur le matériel : le service de la session, la résidence, et l'avis
/// où se dit la phrase d'un geste.
@MainActor
struct PorteMateriel {
    let service: any ServiceMateriel
    let installation: Installation
    let avis: AvisDuGeste
}

/// L'état de « Matériel & clés » (#910) : la liste et ses Archives, les filtres, la fiche
/// ouverte, et LE geste en vol — un seul à la fois, qui gèle les autres (un appui = un envoi).
///
/// Un geste réussi remplace la fiche par celle que le serveur REND, et l'annonce se compose
/// d'elle. Un geste refusé — le 409 d'un écran en retard, surtout — dit la phrase du serveur
/// et RELIT la liste : ce qui est affiché n'était plus vrai. Une lecture partie avant un geste et
/// arrivée après lui ne dit plus vrai non plus : elle se refait (`changements`, #932).
@MainActor @Observable
final class EtatMateriel {
    private(set) var objets: [ObjetCommun]?
    private(set) var archives: [ObjetCommun] = []
    private(set) var erreur: String?
    /// Un autre filtre, une autre recherche : le bandeau replié à la main se rouvre s'il est le seul.
    var filtre = FiltreObjets() {
        didSet { if filtre != oldValue { bandeau.autreListe() } }
    }
    /// Le bandeau choisi : un par type, et les Archives (#927).
    private(set) var bandeau = Depli<BandeauObjets>.jamais
    /// La fiche dépliée : une à la fois, comme l'accordéon du site.
    var ouverte: Int?
    /// La fiche que son étiquette demande (#926), tant que la liste n'a pas répondu.
    private var visee: Int?
    /// La fiche à rouvrir si l'écran se reconstruit : celle qu'on attend, sinon la dépliée (`ficheTenue`).
    var tenue: Int? { visee ?? ouverte }
    /// La fiche qu'on vient d'ajouter, ou que son étiquette demande, que l'écran amène sous les yeux puis oublie.
    var aMontrer: Int?
    /// La fiche dont un geste est parti ; tant qu'il vole, aucun autre ne part.
    private(set) var enVol: Int?
    /// Compte les gestes aboutis : le retour haptique de l'écran.
    private(set) var aboutis = 0
    /// Compte ce que l'écran a changé de lui-même — une fiche rendue par un geste, ajoutée, rangée,
    /// supprimée : une lecture qui l'a vu bouger pendant son vol est en retard (#932).
    private var changements = 0

    var occupe: Bool { enVol != nil }
    var retenus: [ObjetCommun] { filtre.retenus(objets ?? []) }
    /// Les bandeaux de la liste filtrée, et celui qui est ouvert.
    var sections: [SectionObjets] { SectionObjets.liste(retenus, archives: filtre.retenus(archives)) }
    var bandeauOuvert: BandeauObjets? { SectionObjets.ouverte(sections, bandeau) }
    /// Les rangements déjà saisis, proposés à une fiche neuve (`rangementsConnus`).
    var rangements: [String] {
        Array(Set(((objets ?? []) + archives).map(\.rangement))).sorted {
            $0.localizedStandardCompare($1) == .orderedAscending
        }
    }

    func basculer(_ bandeau: BandeauObjets) {
        self.bandeau = bandeauOuvert == bandeau ? .replie : .ouvert(bandeau)
    }

    /// Déplie une fiche ET son bandeau, hors de tout filtre : pliée dedans, elle resterait hors de vue.
    private func montrer(_ objet: ObjetCommun) {
        filtre = FiltreObjets()
        bandeau = .ouvert(objet.bandeau)
        ouverte = objet.id
    }

    func charger(_ porte: PorteMateriel) async {
        do {
            var lus: (actifs: [ObjetCommun], ranges: [ObjetCommun])
            var avant: Int
            // Un geste a abouti pendant la lecture : elle peut dater d'avant lui, et reprendrait la clé
            // qu'on vient de prendre. Elle se refait ; si la suivante tombe, l'écran garde ce qu'il a.
            repeat {
                avant = changements
                async let actifs = porte.service.objets(porte.installation, archives: false)
                async let ranges = porte.service.objets(porte.installation, archives: true)
                lus = try await (actifs, ranges)
            } while avant != changements
            (objets, archives) = lus
            erreur = nil
            montrerLaVisee(porte)
        } catch {
            guard objets != nil else {
                // La fiche demandée reste à montrer : « Réessayer » l'ouvrira.
                erreur = ErreurService.phrase(error, sinon: TextesMateriel.erreurTitre)
                return
            }
            if visee != nil {
                visee = nil
                porte.avis.dire(ErreurService.depuis(error).phrase, ton: .error)
            }
        }
    }

    /// La fiche dont on vient de lire l'étiquette (`viser` du site, #926) : dépliée, son bandeau ouvert. Absente
    /// de la liste affichée, la liste se relit avant de dire qu'elle n'existe plus ; une première lecture en
    /// route répondra elle-même.
    func viser(_ fiche: Int, par porte: PorteMateriel) async {
        visee = fiche
        if (objets ?? []).contains(where: { $0.id == fiche }) {
            montrerLaVisee(porte)
        } else if objets != nil || erreur != nil {
            await charger(porte)
        }
    }

    private func montrerLaVisee(_ porte: PorteMateriel) {
        guard let fiche = visee else { return }
        visee = nil
        if let objet = objets?.first(where: { $0.id == fiche }) {
            montrer(objet)
            aMontrer = fiche
        } else if let rangee = archives.first(where: { $0.id == fiche }) {
            porte.avis.dire(TextesMateriel.auxArchives(rangee.repere), ton: .info)
        } else {
            porte.avis.dire(TextesMateriel.ficheAbsente, ton: .error)
        }
    }

    /// Un geste d'un appui : sa phrase à l'avis. Rend vrai s'il a abouti.
    @discardableResult
    func agir(_ geste: GesteObjet, par porte: PorteMateriel) async -> Bool {
        await envoyer(sur: geste.objet ?? objet(de: geste)?.id, par: porte) {
            let rendu = try await porte.service.agir(geste, dans: porte.installation)
            self.remplacer(rendu)
            return AnnonceObjet.phrase(geste, rendu: rendu)
        }
    }

    /// Le geste d'une FEUILLE (« Confier à… », « Autre date », « Réapprovisionner ») : sa phrase lui revient,
    /// qu'elle dit une fois fermée ; un refus aussi, qui se lit en tête de feuille — la liste relue d'abord.
    func soumettre(_ geste: GesteObjet, par porte: PorteMateriel) async throws -> String {
        let rendu = try await relueAuRefus(porte) { try await porte.service.agir(geste, dans: porte.installation) }
        remplacer(rendu)
        aboutis += 1
        return AnnonceObjet.phrase(geste, rendu: rendu)
    }

    /// L'envoi d'une FEUILLE : son refus lui revient, la liste relue d'abord — ce qui est affiché
    /// n'était plus vrai (un collègue a sorti un exemplaire, pris ce repère).
    private func relueAuRefus<Rendu: Sendable>(
        _ porte: PorteMateriel, _ envoi: () async throws -> Rendu
    ) async throws -> Rendu {
        do {
            return try await envoi()
        } catch {
            await charger(porte)
            throw error
        }
    }

    /// Le type et le rangement de la dernière fiche ajoutée : la suivante les reprend.
    private(set) var ficheNeuve = SaisieObjet()

    /// La fiche ajoutée s'ouvre : on vient de la créer, on veut la voir (et l'étiqueter).
    func ajouter(_ saisie: SaisieObjet, par porte: PorteMateriel) async throws {
        let cree = try await relueAuRefus(porte) {
            try await porte.service.ajouter(saisie, dans: porte.installation)
        }
        // Une relecture passée pendant l'envoi la porte peut-être déjà : elle n'entre pas deux fois.
        objets = (objets ?? []).filter { $0.id != cree.id } + [cree]
        changements += 1
        montrer(cree)
        ficheNeuve = SaisieObjet(
            nature: saisie.nature, rangement: saisie.rangementPropre, perimetre: saisie.perimetre)
        aboutis += 1
        // L'ordre de la liste est celui du serveur.
        await charger(porte)
        aMontrer = cree.id
    }

    func corriger(_ objet: ObjetCommun, _ saisie: SaisieObjet, par porte: PorteMateriel) async throws {
        let correction = saisie.correction(de: objet)
        guard !correction.vide else { return }
        remplacer(
            try await relueAuRefus(porte) {
                try await porte.service.corriger(objet.id, correction, dans: porte.installation)
            })
        aboutis += 1
    }

    func archiver(_ objet: ObjetCommun, _ archivee: Bool, par porte: PorteMateriel) async {
        _ = await envoyer(sur: objet.id, par: porte) {
            try await porte.service.archiver(objet.id, archivee, dans: porte.installation)
            // La fiche change de liste ICI : la relecture, qui la remet à sa place du serveur, peut tomber.
            var rangee = objet
            rangee.archivee = archivee
            self.objets?.removeAll { $0.id == objet.id }
            self.archives.removeAll { $0.id == objet.id }
            if archivee { self.archives.insert(rangee, at: 0) } else { self.objets = (self.objets ?? []) + [rangee] }
            self.changements += 1
            await self.charger(porte)
            return archivee ? TextesMateriel.auxArchives(objet.repere) : TextesMateriel.restauree
        }
    }

    func supprimer(_ objet: ObjetCommun, par porte: PorteMateriel) async {
        _ = await envoyer(sur: objet.id, par: porte) {
            try await porte.service.supprimer(objet.id, dans: porte.installation)
            self.archives.removeAll { $0.id == objet.id }
            self.changements += 1
            return TextesMateriel.ficheSupprimee
        }
    }

    private func envoyer(
        sur objet: Int?, par porte: PorteMateriel, _ envoi: () async throws -> String
    ) async -> Bool {
        guard enVol == nil else { return false }
        enVol = objet ?? -1
        defer { enVol = nil }
        do {
            porte.avis.dire(try await envoi())
            aboutis += 1
            return true
        } catch {
            porte.avis.dire(ErreurService.depuis(error).phrase, ton: .error)
            await charger(porte)
            return false
        }
    }

    private func remplacer(_ rendu: ObjetCommun) {
        changements += 1
        if let i = objets?.firstIndex(where: { $0.id == rendu.id }) { objets?[i] = rendu }
        if let i = archives.firstIndex(where: { $0.id == rendu.id }) { archives[i] = rendu }
    }

    private func objet(de geste: GesteObjet) -> ObjetCommun? {
        guard let sortie = geste.sortie else { return nil }
        return objets?.first { $0.sorties.contains { $0.id == sortie } }
    }
}

extension GesteObjet {
    /// La fiche que le geste nomme ; `nil` quand il nomme un exemplaire sorti.
    var objet: Int? {
        switch self {
        case .prendre(let objet, _), .confier(let objet, _), .vu(let objet), .perdre(let objet, _),
            .retrouver(let objet), .panne(let objet, _), .consommer(let objet), .reapprovisionner(let objet, _):
            objet
        case .rendre, .retour: nil
        }
    }

    var sortie: Int? {
        switch self {
        case .rendre(let sortie), .retour(let sortie, _): sortie
        default: nil
        }
    }
}

/// La phrase qui suit un geste (`materiel-gestes.ts`), composée de ce que le serveur a RENDU :
/// le jour d'un retour est celui qu'il a posé, jamais un jour calculé ici.
enum AnnonceObjet {
    static func phrase(_ geste: GesteObjet, rendu: ObjetCommun) -> String {
        let repere = rendu.repere
        switch geste {
        case .prendre:
            return retour(repere, rendu.sorties.last(where: \.moi)?.retourPrevu)
        case .retour(let sortie, _):
            return retour(repere, rendu.sorties.first { $0.id == sortie }?.retourPrevu)
        case .rendre: return TextesMateriel.annonceRendu(repere, rendu.ouSeRange)
        case .confier: return TextesMateriel.annonceConfie(repere)
        case .vu: return TextesMateriel.annonceVu(repere)
        case .perdre: return TextesMateriel.annoncePerdu(repere)
        case .retrouver: return TextesMateriel.annonceRetrouve(repere)
        case .panne(_, let enPanne):
            return enPanne ? TextesMateriel.annoncePanne(repere) : TextesMateriel.annonceRepare(repere)
        case .consommer: return TextesStock.annoncePris(repere, reste: rendu.quantite)
        case .reapprovisionner: return TextesStock.annonceEnStock(repere, rendu.quantite)
        }
    }

    private static func retour(_ repere: String, _ jour: String?) -> String {
        jour.map { TextesMateriel.annonceRetour(repere, FormatsDuSite.date($0)) }
            ?? TextesMateriel.annoncePermanente(repere)
    }
}
