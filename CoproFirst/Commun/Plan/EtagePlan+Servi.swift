// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import CoreGraphics
import OpenAPIRuntime

/// Du contrat au dessin (#747). Les coordonnées y sont des listes sans type : une forme illisible est
/// écartée, un étage sans cadre lisible ne se dessine pas.
extension EtagePlan {
    init?(_ lu: Components.Schemas.NiveauDeMesLots) {
        guard let cadre = CGRect(servi: lu.cadre) else { return nil }
        self.init(
            id: lu.id, batimentId: lu.batimentId, batiment: lu.batiment, libelle: lu.libelle, lots: lu.lots,
            cadre: cadre,
            orientations: OrientationsDuPlan(
                haut: lu.orientations.haut?.nulSiVide, droite: lu.orientations.droite?.nulSiVide,
                gauche: lu.orientations.gauche?.nulSiVide, bas: lu.orientations.bas?.nulSiVide),
            contours: lu.contours.map { $0.compactMap(CGPoint.init(servi:)) },
            zones: lu.zones.compactMap(ZoneDuPlan.init),
            entrees: (lu.entrees ?? []).compactMap(EntreeDuPlan.init),
            signes: (lu.signes ?? []).compactMap(SigneDuPlan.init),
            legende: lu.legende.map { TeinteNommee(teinte: $0.teinte, libelle: $0.libelle) },
            signesDeLegende: (lu.legendeSignes ?? []).map {
                SigneNomme(nature: $0.nature.brute, libelle: $0.libelle)
            },
            portions: (lu.portions ?? []).compactMap(PortionDuPlan.init))
    }
}

extension Components.Schemas.NiveauDeMesLots {
    /// Le niveau que le conseil lit (#747), réduit à ce qui se trace : un seul branchement vers le dessin.
    init(_ lu: Components.Schemas.NiveauPlan) {
        self.init(
            batiment: lu.batiment, batimentId: lu.batimentId, cadre: lu.cadre, contours: lu.contours,
            entrees: lu.entrees, etage: lu.etage, id: lu.id, legende: lu.legende, legendeSignes: lu.legendeSignes,
            libelle: lu.libelle, lots: lu.lots, orientations: lu.orientations, portions: lu.portions,
            signes: lu.signes,
            zones: lu.zones.map {
                Components.Schemas.ZoneAuTrait(
                    centre: $0.centre, id: $0.id, libelle: $0.libelle, lots: $0.lots, partagee: $0.partagee,
                    points: $0.points, seuils: $0.seuils, teinte: $0.teinte)
            })
    }
}

extension ZoneDuPlan {
    init?(_ lu: Components.Schemas.ZoneAuTrait) {
        guard let centre = CGPoint(servi: lu.centre) else { return nil }
        self.init(
            id: lu.id, teinte: lu.teinte, libelle: lu.libelle, centre: centre,
            points: lu.points.compactMap(CGPoint.init(servi:)),
            seuils: lu.seuils.map { $0.compactMap(CGPoint.init(servi:)) },
            lots: lu.lots.map { LotDeZoneDuPlan(id: $0.id, nom: $0.nomDuLot) }, partagee: lu.partagee ?? false)
    }
}

extension EntreeDuPlan {
    init?(_ lu: Components.Schemas.EntreePlan) {
        guard let depuis = CGPoint(servi: lu.depuis), let vers = CGPoint(servi: lu.vers) else { return nil }
        self.init(depuis: depuis, vers: vers, libelle: lu.libelle, aCeNiveau: lu.aCeNiveau)
    }
}

extension SigneDuPlan {
    init?(_ lu: Components.Schemas.SignePlan) {
        guard let point = CGPoint(servi: lu.point) else { return nil }
        self.init(
            nature: lu.nature.brute, point: point, angle: lu.angle?.value1?.rawValue ?? lu.angle?.value2,
            libelle: lu.libelle, texte: lu.texte?.nulSiVide)
    }
}

extension PortionDuPlan {
    init?(_ lu: Components.Schemas.Portion) {
        guard let cadre = CGRect(servi: lu.cadre) else { return nil }
        self.init(batimentId: lu.batimentId, batiment: lu.batiment, cadre: cadre, lots: lu.lots)
    }
}

extension OpenAPIArrayContainer {
    /// Ses nombres ; `nil` si un élément n'en est pas un.
    fileprivate var nombres: [CGFloat]? {
        let lus = value.compactMap { ($0 as? Double) ?? ($0 as? Int).map(Double.init) }
        return lus.count == value.count ? lus.map { CGFloat($0) } : nil
    }
}

extension CGPoint {
    /// `[x, y]`, en mètres.
    init?(servi: OpenAPIArrayContainer) {
        guard let n = servi.nombres, n.count == 2 else { return nil }
        self.init(x: n[0], y: n[1])
    }
}

extension CGRect {
    /// `[x, y, largeur, hauteur]`, en mètres.
    fileprivate init?(servi: OpenAPIArrayContainer) {
        guard let n = servi.nombres, n.count == 4, n[2] > 0, n[3] > 0 else { return nil }
        self.init(x: n[0], y: n[1], width: n[2], height: n[3])
    }
}
