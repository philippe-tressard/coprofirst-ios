// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// Ce qu'un bail sert au-dessus du plancher, relu dans le corps servi (`CorpsServi.garder`) de
/// `BailOut` et de `BailArrivantOut`, par numéro de bail (contrat 3.36.0, coprofirst#3934, #3936, #754) :
/// - `locataire_cle` : la PERSONNE du locataire — ses baux forment un bloc, qu'il ait un compte ou non ;
/// - `acces_par_le_conseil` (route du conseil seule) : le conseil confie et reprend les badges de ce bail ;
/// - `bienvenue_publiee` (route du conseil seule, contrat 3.38.0, coprofirst#3935, #760) : la personne a déjà
///   son message de bienvenue.
struct BauxServisAuDessus: Sendable {
    private let parId: [Int: Champs]

    /// `nil`, illisible ou d'une installation antérieure : ni clé, ni geste (défaut fermé).
    init(corps: Data?) {
        let relus = Relecture.auDessusDuPlancher([Champs].self, corps: corps) ?? []
        parId = Dictionary(
            relus.compactMap { lu in lu.id.map { ($0, lu) } }, uniquingKeysWith: { premier, _ in premier })
    }

    func cle(_ id: Int) -> String? { parId[id]?.locataireCle?.nulSiVide }
    func accesParLeConseil(_ id: Int) -> Bool { parId[id]?.accesParLeConseil ?? false }
    func bienvenuePubliee(_ id: Int) -> Bool? { parId[id]?.bienvenuePubliee }

    private struct Champs: Decodable, Sendable {
        let id: Int?
        let locataireCle: String?
        let accesParLeConseil: Bool?
        let bienvenuePubliee: Bool?
    }
}

extension Bail {
    /// Une liste de baux servie, et ce que son corps dit au-dessus du plancher — le MÊME branchement
    /// pour les routes du bailleur, celle du conseil et l'API simulée.
    static func lus(_ servis: [some BailServi], corps: Data?) -> [Bail] {
        let auDessus = BauxServisAuDessus(corps: corps)
        return servis.map { servi in
            var bail = Bail(servi)
            bail.cleServie = auDessus.cle(servi.id)
            bail.accesParLeConseil = auDessus.accesParLeConseil(servi.id)
            bail.bienvenuePubliee = auDessus.bienvenuePubliee(servi.id)
            return bail
        }
    }
}

extension [Bail] {
    /// Les AUTRES baux en cours de la même personne, qu'une correction de ses coordonnées doit suivre —
    /// sinon corriger un nom couperait son bloc en deux (`bauxDeLaPersonne` du site). Sans compte, le même
    /// nom fait la même clé, mais deux homonymes ne sont pas une personne : seuls suivent les baux dont la
    /// saisie était identique. Un compte se lit de son compte : rien à reporter.
    func autresDeLaPersonne(que cible: Bail) -> [Bail] {
        guard cible.locataireId == nil, let cle = cible.cleServie else { return [] }
        return filter {
            $0.id != cible.id && $0.enCours && $0.cleServie == cle && $0.saisieDuLocataire == cible.saisieDuLocataire
        }
    }
}

extension Bail {
    /// Le locataire tel qu'il a été saisi, à la casse et aux blancs près.
    fileprivate var saisieDuLocataire: [String] {
        [locataireNom, locatairePrenom, locataireEmail, locataireTelephone].map {
            ($0 ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        }
    }
}
