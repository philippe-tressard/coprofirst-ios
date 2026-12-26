// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import CoreGraphics

/// Du contrat à l'écran : le même branchement pour le service réel et l'API simulée.
extension NiveauResume {
    init(_ lu: Components.Schemas.NiveauResume) {
        self.init(
            id: lu.id, batimentId: lu.batimentId, batiment: lu.batiment, etage: lu.etage, libelle: lu.libelle,
            lots: lu.lots)
    }
}

extension CaseDeLot {
    init(_ lu: Components.Schemas.CaseLot) {
        self.init(
            id: lu.id, numero: lu.numero, numeroUsage: lu.numeroUsage?.nulSiVide, libelleNature: lu.libelleNature,
            nomCourant: lu.nomCourant?.nulSiVide, nom: lu.nomDuLot, photos: lu.photos ?? [])
    }
}

extension SchemaDeCoupe {
    /// Les bâtiments, puis les sous-sols par circulation, puis les lots sans bâtiment (`CoupeLots.svelte`).
    init(_ lu: Components.Schemas.SchemaCoupe) {
        var blocs = lu.batiments.map { batiment in
            BlocDeCoupe(
                id: "batiment.\(batiment.id)", titre: batiment.libelle,
                rangees: batiment.niveaux.map {
                    RangeeDeLots(
                        intitule: $0.libelle.nulSiVide ?? TextesPlanLots.etageInconnu,
                        lots: $0.lots.map(CaseDeLot.init))
                })
        }
        blocs += lu.sousSols.map { niveau in
            BlocDeCoupe(
                id: "sous-sol.\(niveau.etage)", titre: niveau.libelle, photos: niveau.photos ?? [],
                rangees: niveau.circulations.map {
                    RangeeDeLots(
                        intitule: $0.libelle?.nulSiVide ?? TextesPlanLots.sansCirculation,
                        lots: $0.lots.map(CaseDeLot.init))
                })
        }
        if !lu.nonSitues.isEmpty {
            blocs.append(
                BlocDeCoupe(
                    id: "non-situes", titre: TextesPlanLots.nonSitues, aide: TextesPlanLots.aideNonSitues,
                    rangees: [RangeeDeLots(intitule: "", lots: lu.nonSitues.map(CaseDeLot.init))]))
        }
        self.init(blocs: blocs)
    }
}

extension PlanDeResidence {
    /// Les bâtiments seuls : un contour sans bâtiment ne se trace qu'à l'administration (`formesDuPlan`).
    init?(_ lu: Components.Schemas.PlanResidence) {
        guard lu.situe == true, let largeur = lu.largeur, let hauteur = lu.hauteur, largeur > 0, hauteur > 0
        else { return nil }
        let batiments = (lu.contours ?? []).compactMap { contour -> ContourDeBatiment? in
            guard contour.batimentId != nil, let centre = CGPoint(servi: contour.centre) else { return nil }
            return ContourDeBatiment(
                id: contour.id, points: contour.points.compactMap(CGPoint.init(servi:)), centre: centre,
                libelle: contour.notable ? contour.libelle?.nulSiVide ?? String(contour.rang) : nil)
        }
        self.init(
            largeur: CGFloat(largeur), hauteur: CGFloat(hauteur),
            parcelles: (lu.parcelles ?? []).map { $0.compactMap(CGPoint.init(servi:)) },
            batiments: batiments, source: lu.source ?? "")
    }
}
