// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Ce qu'une fiche du conseil sert au-dessus de la release dont ses schémas sont tirés (v4.27.0,
/// `AU_DESSUS_DU_PLANCHER`), relu dans le corps servi (contrat 3.41.0) : la date d'entrée d'un bail que personne ne
/// connaît (coprofirst#3956, #756), et le locataire chez qui est un badge (#758). Une déclaration `fiches` remontée
/// à une release qui les type retire ce fichier.
struct FichesServiesAuDessus: Sendable {
    private let inconnues: Set<Int>
    /// Par type ET numéro : ceux des badges et des télécommandes se chevauchent.
    private let locataires: [String: String]

    init(corps: Data?) {
        let relue = Relecture.auDessusDuPlancher(Fiche.self, corps: corps)
        inconnues = Set((relue?.baux ?? []).filter { $0.dateEntreeConnue == false }.compactMap(\.id))
        locataires = Dictionary(
            (relue?.acces ?? []).compactMap { acces in
                guard let id = acces.id, let type = acces.typeAcces, let nom = acces.locataireNom?.nulSiVide
                else { return nil }
                return ("\(type)-\(id)", nom)
            }, uniquingKeysWith: { premier, _ in premier })
    }

    func completer(_ baux: [BailDeFiche]) -> [BailDeFiche] {
        baux.map { bail in
            var lu = bail
            lu.entreeConnue = !inconnues.contains(bail.id)
            return lu
        }
    }

    func completer(_ acces: [AccesDeFiche]) -> [AccesDeFiche] {
        acces.map { servi in
            var lu = servi
            lu.acces.locataireNom = locataires[servi.id]
            return lu
        }
    }

    private struct Fiche: Decodable {
        let baux: [BailRelu]?
        let acces: [AccesRelu]?
    }

    private struct BailRelu: Decodable {
        let id: Int?
        let dateEntreeConnue: Bool?
    }

    private struct AccesRelu: Decodable {
        let id: Int?
        let typeAcces: String?
        let locataireNom: String?
    }
}
