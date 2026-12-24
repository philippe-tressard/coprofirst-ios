// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import Testing

@testable import CoproFirst

/// Le message de bienvenue d'un nouveau locataire (#760, coprofirst#3935, contrat 3.38.0) : à qui il s'offre,
/// ce qui part — jamais au groupe d'office —, et une seule fois par personne.
@Suite struct BienvenueTests {
    private static let route = "POST /bailleur/arrivants/5/bienvenue"

    private func residence(_ contrat: VersionContrat = .bienvenue) -> Installation {
        var residence = ServiceSimule.residence
        residence.versionContrat = contrat.description
        return residence
    }

    private func arrivant() throws -> Bail { try #require(try FixturesArrivants.sansBailleurLus().first) }

    @Test func laPorteSOuvreAuContrat() async {
        #expect(residence().sert(.bienvenue))
        #expect(!residence(.accesDuBail).sert(.bienvenue))
        await #expect(throws: ErreurService.self) {
            try await ServiceSimule(delai: .zero).accueillir(bail: 5, auGroupe: false, dans: residence(.accesDuBail))
        }
    }

    @Test func ilNeSOffreQuACeQueLeServeurAccepte() throws {
        var bail = try arrivant()
        #expect(bail.bienvenuePubliee == false && bail.aAccueillir, "relu du corps servi")
        bail.bienvenuePubliee = true
        #expect(!bail.aAccueillir, "déjà publié")
        bail.bienvenuePubliee = nil
        #expect(!bail.aAccueillir, "la résidence ne le dit pas : fermé")
        bail.bienvenuePubliee = false
        bail.locataireNomServi = " "
        #expect(!bail.aAccueillir, "sans nom")
        bail = try arrivant()
        bail.statut = "termine"
        #expect(!bail.aAccueillir, "bail terminé")
    }

    /// `arrivee_ancienne` (contrat 4.4.0, #768), relu du corps servi : vrai, le bouton disparaît ; faux ou absent
    /// (une installation antérieure), il reste.
    @Test(arguments: [("true", false), ("false", true), (nil, true)] as [(String?, Bool)])
    func uneArriveeAncienneNeSAccueillePlus(servi: String?, offert: Bool) throws {
        let champ = #", "arrivee_ancienne": false"#
        #expect(FixturesArrivants.sansBailleur.contains(champ))
        let json = FixturesArrivants.sansBailleur.replacingOccurrences(
            of: champ, with: servi.map { #", "arrivee_ancienne": \#($0)"# } ?? "")
        let baux = Bail.lus(
            try FixturesAcces.lire([Components.Schemas.BailArrivantOut].self, json), corps: Data(json.utf8))
        #expect(baux.count == 2 && baux.allSatisfy { $0.aAccueillir == offert })
    }

    @Test func leGroupeNEstJamaisDOffice() async throws {
        let serveur = ServeurParMethode([Self.route: (.created, #"{"ticket_id": 41, "whatsapp": false}"#)])
        let service = ServiceAPI(transport: { _ in serveur })
        for auGroupe in [false, true] {
            #expect(try await !service.accueillir(bail: 5, auGroupe: auGroupe, dans: residence()))
            let corps = try #require(serveur.corps(de: Self.route))
            let lu = try #require(try JSONSerialization.jsonObject(with: corps) as? [String: Bool])
            #expect(lu == ["partager_whatsapp": auGroupe])
        }
    }

    /// La case cochée n'est pas l'envoi : l'avis dit quand la diffusion est éteinte.
    @Test func lAvisDitCeQuiEstParti() {
        let publie = PhraseAvis(texte: "Message de bienvenue publié")
        #expect(TextesBienvenue.publie(demandeAuGroupe: false, parti: false) == publie)
        #expect(TextesBienvenue.publie(demandeAuGroupe: true, parti: true) == publie)
        let eteinte = TextesBienvenue.publie(demandeAuGroupe: true, parti: false)
        #expect(eteinte.ton == .info && eteinte.texte.hasSuffix("rien n'y est parti."))
    }

    @Test func leSecondEnvoiEstRefuseAvecLaPhraseDuServeur() async {
        let phrase = "Le message de bienvenue de ce locataire a déjà été publié."
        let serveur = ServeurParMethode([Self.route: (.conflict, #"{"detail": "\#(phrase)"}"#)])
        do {
            _ = try await ServiceAPI(transport: { _ in serveur })
                .accueillir(bail: 5, auGroupe: false, dans: residence())
            Issue.record("le refus doit remonter")
        } catch {
            #expect(ErreurService.depuis(error).phrase == phrase)
        }
    }

    /// Accueillir par un bail ferme le geste sur TOUS ceux de la personne, sans toucher les autres.
    @Test func laSimulationAccueilleUnePersonneUneFois() throws {
        let magasin = BauxSimules()
        try magasin.accueillir(bail: 5)
        let baux = try magasin.conseil()
        #expect(baux.filter { $0.bienvenuePubliee == true }.map(\.id).sorted() == [5, 6])
        #expect(baux.filter { [5, 6].contains($0.id) }.allSatisfy { !$0.aAccueillir })
        #expect(throws: ErreurService.self) { try magasin.accueillir(bail: 6) }
        #expect(try magasin.plancher().allSatisfy { $0.bienvenuePubliee == nil }, "la gestion du bailleur l'ignore")
    }
}
