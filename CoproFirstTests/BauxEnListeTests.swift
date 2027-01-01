// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import Testing

@testable import CoproFirst

// La liste des baux se cherche, nomme le bailleur et se plie par locataire puis par lot (#906,
// coprofirst#4364). Ce qui se prouve ici : les règles, hors des vues. L'écran : `BauxSectionsUITests`.

private func bail(
    _ id: Int, lot: Int, cle: String, nom: String = "Camille EXEMPLE", bailleur: String? = nil,
    courriel: String? = nil, telephone: String? = nil
) -> Bail {
    var bail = Bail(
        id: id, lotId: lot, statut: "actif", locataireId: nil, locatairePrenom: nil, locataireNom: nil,
        locataireEmail: courriel, locataireTelephone: telephone, dateEntree: "2026-01-01", dateSortiePrevue: nil,
        dateSortieReelle: nil, notes: nil, objets: [], locataireNomServi: nom)
    bail.cleServie = cle
    bail.bailleurNomServi = bailleur
    return bail
}

private let lots = [31, 32, 33].map { numero in
    LotDuCompte(id: numero, numero: "\(numero)", batimentNom: "Bât. B", nomServi: "Cave (lot \(numero))")
}

private let celeste = [bail(24, lot: 33, cle: "nom:celeste", nom: "Céleste EXEMPLE", bailleur: "")]
private let alex = [
    bail(21, lot: 31, cle: "nom:alex", nom: "Alex EXEMPLE", bailleur: "Dominique EXEMPLE",
         courriel: "alex@example.com", telephone: "01 99 00 00 45"),
    bail(22, lot: 32, cle: "nom:alex", nom: "Alex EXEMPLE", bailleur: "Sacha EXEMPLE"),
]
private var groupes: [BauxEnListe.Groupe] { GroupesDeBaux.parLocataire(alex + celeste) }

private func trouves(_ recherche: String) -> [String] {
    BauxEnListe.chercher(groupes, lots: lots, recherche).map(\.cle)
}

@Suite struct RechercheDesBauxTests {
    @Test func sansAccentNiMajusculeEtTousLesMots() {
        #expect(trouves("celeste") == ["nom:celeste"])
        #expect(trouves("CÉLESTE cave") == ["nom:celeste"])
        #expect(trouves("celeste dominique").isEmpty)
        #expect(trouves("  ") == ["nom:alex", "nom:celeste"])
    }

    @Test func leLotLeBailleurLeCourrielEtLeTelephone() {
        #expect(trouves("lot 33") == ["nom:celeste"])
        #expect(trouves("sacha") == ["nom:alex"])
        #expect(trouves("alex@example") == ["nom:alex"])
        #expect(trouves("01 99 00 00 45") == ["nom:alex"])
        #expect(trouves("0199000045") == ["nom:alex"])
    }

    @Test func laPersonneTrouveeGardeTousSesLots() {
        let lignes = BauxEnListe.chercher(groupes, lots: lots, "lot 32")
        #expect(lignes.map { $0.elements.map(\.id) } == [[21, 22]])
    }
}

@Suite struct BailleurDesBauxTests {
    /// Les trois cas servis : absent (on se tait), vide (on le dit), un ou plusieurs noms.
    @Test func leBailleurSeDitOuSeTait() {
        #expect(BauxEnListe.phraseBailleur([bail(1, lot: 31, cle: "a")]) == nil)
        #expect(BauxEnListe.phraseBailleur(celeste) == TextesBauxEnListe.bailleurNonRenseigne)
        #expect(BauxEnListe.phraseBailleur([alex[0], alex[0]]) == TextesBauxEnListe.bailleur("Dominique EXEMPLE"))
        #expect(
            BauxEnListe.phraseBailleur(alex)
                == TextesBauxEnListe.bailleurs("Dominique EXEMPLE, Sacha EXEMPLE"))
    }

    /// Un nom connu et un inconnu sont deux bailleurs : chaque lot dit le sien.
    @Test func unInconnuCompteCommeDifferent() {
        let meles = [alex[0], celeste[0]]
        #expect(BauxEnListe.bailleurs(meles).count == 2)
        #expect(BauxEnListe.phraseBailleur(meles) == TextesBauxEnListe.bailleur("Dominique EXEMPLE"))
    }
}

/// Le champ servi (`bailleur_nom_affiche`), au conseil seul, lu par le même branchement que le service réel.
@Suite struct BailleurServiTests {
    private let corps = #"""
        [{"id": 9, "lot_id": 31, "bailleur_id": null, "locataire_id": null, "locataire_nom": "du lot 31",
          "locataire_prenom": "Locataire", "locataire_email": null, "locataire_telephone": null,
          "locataire_nom_affiche": "Locataire DU LOT 31", "locataire_cle": "nom:locataire du lot 31",
          "date_entree": "2026-01-01", "date_sortie_prevue": null, "date_sortie_reelle": null,
          "statut": "actif", "notes": null, "cree_le": "2026-01-01T10:00:00Z",
          "mis_a_jour_le": "2026-01-01T10:00:00Z", "objets": []BAILLEUR}]
        """#

    private func lu(_ champ: String) throws -> String? {
        let json = corps.replacingOccurrences(of: "BAILLEUR", with: champ)
        let servis = try FixturesAcces.lire([Components.Schemas.BailArrivantOut].self, json)
        return Bail.lus(servis, corps: Data(json.utf8)).first?.bailleurNomServi
    }

    @Test func absentNulVideOuNomme() throws {
        #expect(try lu("") == nil)
        #expect(try lu(#", "bailleur_nom_affiche": null"#) == nil)
        #expect(try lu(#", "bailleur_nom_affiche": """#) == "")
        #expect(try lu(#", "bailleur_nom_affiche": "Camille EXEMPLE""#) == "Camille EXEMPLE")
    }
}

@Suite struct PliDesBauxTests {
    private let seul = GroupesDeBaux.parLocataire(celeste)

    @Test func toutEstReplieALArriveeSaufLeSeul() {
        let pli = PliDesBaux()
        #expect(pli.sectionOuverte(groupes) == nil)
        #expect(pli.sectionOuverte(seul) == "nom:celeste")
        #expect(pli.lotOuvert(alex) == nil)
        #expect(pli.lotOuvert(celeste) == 24)
    }

    @Test func uneSeuleSectionALaFois() {
        var pli = PliDesBaux()
        pli.basculer(groupes[0], parmi: groupes)
        #expect(pli.sectionOuverte(groupes) == "nom:alex")
        pli.basculer(groupes[1], parmi: groupes)
        #expect(pli.sectionOuverte(groupes) == "nom:celeste")
        pli.basculer(groupes[1], parmi: groupes)
        #expect(pli.sectionOuverte(groupes) == nil)
    }

    @Test func leSeulReplieNeSeRouvrePasSaufSurUneAutreListe() {
        var pli = PliDesBaux()
        pli.basculer(seul[0], parmi: seul)
        #expect(pli.sectionOuverte(seul) == nil)
        pli.recherche = "celeste"
        #expect(pli.sectionOuverte(seul) == "nom:celeste")
        pli.basculer(seul[0], parmi: seul)
        pli.autreListe()
        #expect(pli.sectionOuverte(seul) == "nom:celeste")
    }

    @Test func unSeulLotALaFoisEtLeSeulReplieLeReste() {
        var pli = PliDesBaux()
        pli.basculerLot(21, parmi: alex)
        #expect(pli.lotOuvert(alex) == 21)
        pli.basculerLot(22, parmi: alex)
        #expect(pli.lotOuvert(alex) == 22)
        pli.basculerLot(22, parmi: alex)
        #expect(pli.lotOuvert(alex) == nil)
        pli.basculerLot(24, parmi: celeste)
        #expect(pli.lotOuvert(celeste) == nil)
    }

    /// Corriger le nom change la clé de la personne : sa section reste ouverte, par le bail.
    @Test func corrigerLeNomNeRefermePas() {
        var pli = PliDesBaux()
        pli.basculer(groupes[0], parmi: groupes)
        pli.basculerLot(22, parmi: alex)
        let renommes = GroupesDeBaux.parLocataire(
            alex.map { bail($0.id, lot: $0.lotId, cle: "nom:autre") } + celeste)
        #expect(pli.sectionOuverte(renommes) == "nom:autre")
        #expect(pli.lotOuvert(renommes[0].elements) == 22)
    }

    @Test func leLotUniqueReplieSeRouvreQuandLaPersonneRevient() {
        var pli = PliDesBaux()
        pli.basculerLot(24, parmi: celeste)
        pli.garder(alex.map(\.id))
        pli.garder((alex + celeste).map(\.id))
        #expect(pli.lotOuvert(celeste) == 24)
    }

    @Test func leLotDUnePersonneRestantAfficheeNeBougePas() {
        var pli = PliDesBaux()
        pli.basculerLot(24, parmi: celeste)
        pli.basculerLot(22, parmi: alex)
        pli.garder((alex + celeste).map(\.id))
        #expect(pli.lotOuvert(celeste) == nil)
        #expect(pli.lotOuvert(alex) == 22)
    }

    @Test func lArrivantEnregistreSouvreEtVideLaRecherche() {
        var pli = PliDesBaux()
        pli.recherche = "alex"
        pli.montrer(celeste[0])
        #expect(pli.recherche.isEmpty)
        #expect(pli.sectionOuverte(groupes) == "nom:celeste")
    }
}
