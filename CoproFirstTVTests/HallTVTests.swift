// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Testing

@testable import CoproFirst

/// L'appairage gardé d'un lancement à l'autre (#218, lot 3), son retrait — et l'écran de hall
/// gardé d'avant la coupure (#464), qui ne se relit plus.
@MainActor
private func hall(_ coffre: CoffreEnMemoire, entree: EntreeTV? = nil) -> HallTV {
    HallTV(
        entree: entree ?? EntreeTV(service: DecouverteFixe(residenceDuHall())),
        service: ServeurFilSimule(lecture: .success(.vide)), memoire: MemoireEcran(coffre: coffre))
}

/// L'appairage se garde au coffre : rallumée, la TV diffuse ; retirée, elle l'oublie et
/// redemande un code pour la même résidence.
@MainActor
@Test func lAppairageSeGardeEtUnRetraitLOublie() {
    let coffre = CoffreEnMemoire()
    let premier = hall(coffre)
    #expect(premier.etape == .entree)
    premier.appairer(residenceDuHall(), jeton: "jeton-1")
    let garde = MemoireEcran.Appairage(residence: residenceDuHall(), jeton: "jeton-1")
    #expect(premier.etape == .diffusion(garde))

    let rallume = hall(coffre)
    #expect(rallume.etape == .diffusion(garde), "rallumée, l'Apple TV reprend sans personne")

    rallume.retirer()
    #expect(rallume.etape == .appairage(residenceDuHall()))
    #expect(MemoireEcran(coffre: coffre).lire() == nil, "le jeton retiré ne se garde pas")
}

/// L'appairage se range avec sa portée, « tv » : c'est elle qui le distingue d'un écran de hall
/// d'avant la coupure.
@Test func lAppairageSeRangeAvecSaPortee() throws {
    let garde = MemoireEcran.Appairage(residence: residenceDuHall(), jeton: "jeton-1")
    let objet = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(garde)) as? [String: Any])
    #expect(objet["portee"] as? String == "tv")
    #expect(objet["jeton"] as? String == "jeton-1")
}

/// Un écran de hall gardé d'avant la coupure (#464) — portée « ecran », ou aucune avant #443 —
/// ne se relit pas : le serveur refuse son jeton partout (coprofirst#3185). Rallumée, la TV
/// l'oublie et redemande un code pour la MÊME résidence, sans nouvelle saisie.
@MainActor
@Test(arguments: [#""portee":"ecran","#, ""])
func unEcranDeHallDAvantLaCoupureRedemandeUnCode(portee: String) async throws {
    let residence = try #require(String(bytes: JSONEncoder().encode(residenceDuHall()), encoding: .utf8))
    let blob = Data(#"{\#(portee)"residence":\#(residence),"jeton":"jeton-ecran"}"#.utf8)
    let coffre = CoffreEnMemoire()
    #expect(coffre.ranger(blob, "ecran-de-hall"))
    #expect(MemoireEcran(coffre: coffre).lire() == nil, "il ne se lit pas en TV du compte")
    #expect(MemoireEcran(coffre: coffre).perime() == residenceDuHall(), "sa résidence se retrouve")

    let entree = EntreeTV(service: DecouverteFixe(residenceDuHall()))
    let tv = hall(coffre, entree: entree)
    await entree.actualisation?.value
    #expect(tv.etape == .appairage(residenceDuHall()), "un nouveau code, pour la même résidence")
    #expect(coffre.lire("ecran-de-hall") == nil, "le jeton refusé ne se garde pas")
    #expect(MemoireEcran(coffre: coffre).perime() == nil)
}

/// Rien de gardé, ou un appairage de la TV du compte : rien de périmé.
@Test func rienDePerimeSansEcranDeHall() {
    let coffre = CoffreEnMemoire()
    #expect(MemoireEcran(coffre: coffre).perime() == nil)
    MemoireEcran(coffre: coffre).ranger(.init(residence: residenceDuHall(), jeton: "jeton-1"))
    #expect(MemoireEcran(coffre: coffre).perime() == nil)
    #expect(MemoireEcran(coffre: coffre).lire()?.jeton == "jeton-1")
}

/// Le jeton de la TV ne s'écrit dans aucune trace (#342) : ni l'appairage gardé, ni l'étape du
/// hall.
@MainActor
@Test func leJetonDeLaTVNeParaitDansAucuneTrace() {
    let garde = MemoireEcran.Appairage(residence: residenceDuHall(), jeton: "jeton-secret-tv")
    let porteurs: [Any] = [garde, HallTV.Etape.diffusion(garde)]
    for porteur in porteurs {
        var vidage = ""
        dump(porteur, to: &vidage)
        for texte in ["\(porteur)", String(reflecting: porteur), vidage] {
            #expect(!texte.contains("jeton-secret"), "le jeton paraît dans « \(texte.prefix(80)) »")
        }
    }
}
