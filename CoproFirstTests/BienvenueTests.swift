// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import Testing

@testable import CoproFirst

/// Le message de bienvenue d'un nouvel arrivant (#760, coprofirst#3935 ; au groupe, #892, coprofirst#4342) : à qui
/// il s'offre, ce qui part au groupe — ce que la case dit —, ce qu'il en est advenu, et une seule fois par personne.
@Suite struct BienvenueTests {
    private static let route = "POST /bailleur/arrivants/5/bienvenue"

    private func residence(_ contrat: VersionContrat = .plancher) -> Installation {
        var residence = ServiceSimule.residence
        residence.versionContrat = contrat.description
        return residence
    }

    private func arrivant() throws -> Bail { try #require(try FixturesArrivants.sansBailleurLus().first) }

    @Test func ilNeSOffreQuACeQueLeServeurAccepte() throws {
        var bail = try arrivant()
        #expect(bail.bienvenuePubliee == false && bail.aAccueillir, "relu du corps servi")
        bail.bienvenuePubliee = true
        #expect(!bail.aAccueillir, "déjà publié")
        bail.bienvenuePubliee = nil
        #expect(!bail.aAccueillir, "le serveur ne le dit pas : fermé")
        bail.bienvenuePubliee = false
        bail.locataireNomServi = " "
        #expect(!bail.aAccueillir, "sans nom")
        bail = try arrivant()
        bail.statut = "termine"
        #expect(!bail.aAccueillir, "bail terminé")
    }

    /// `arrivee_ancienne` (#768), relu du corps servi : vrai, le bouton disparaît ; faux ou absent, il reste.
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

    @Test func leGroupeSuitLaCaseDuBail() async throws {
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

    private static let accueil = "POST /admin/utilisateurs/502/accueil-arrivant"

    private func rendu(_ groupe: String) -> String {
        #"{"notifications_envoyees": 3, "email_syndic": true, "annonce_publiee": true, "#
            + #""consignes_transmises": true, "groupe": "\#(groupe)"}"#
    }

    /// La case d'un compte validé ne part qu'à une résidence qui la sert, et son issue se relit du corps.
    @Test(arguments: [true, false])
    func laCaseDeLAccueilNePartQuOuElleEstServie(coche: Bool) async throws {
        let serveur = ServeurParMethode([Self.accueil: (.ok, rendu("programme"))])
        let service = ServiceAPI(transport: { _ in serveur })
        var demande = AccueilArrivant()
        demande.auGroupe = coche
        for (contrat, attendu) in [(VersionContrat.plancher, Bool?.none), (.accueilAuGroupe, coche)] {
            #expect(try await service.accueillir(502, demande, dans: residence(contrat)) == "programme")
            let corps = try #require(serveur.corps(de: Self.accueil))
            let lu = try #require(try JSONSerialization.jsonObject(with: corps) as? [String: Any])
            #expect(lu["partager_whatsapp"] as? Bool == attendu)
        }
    }

    /// Chaque issue a sa phrase, et seul `programme` se fête. Non demandé, ou une issue d'une version plus récente :
    /// rien, et rien n'échoue.
    @Test func chaqueIssueDuGroupeSeDit() async throws {
        #expect(TextesAuGroupe.annonce("programme")?.ton == .success)
        for issue in ["deja_envoye", "diffusion_eteinte", "sans_annonce"] {
            #expect(TextesAuGroupe.annonce(issue)?.ton == .info, "\(issue)")
        }
        let serveur = ServeurParMethode([Self.accueil: (.ok, rendu("issue_de_demain"))])
        let issue = try await ServiceAPI(transport: { _ in serveur })
            .accueillir(502, AccueilArrivant(), dans: residence(.accueilAuGroupe))
        #expect(issue == "issue_de_demain")
        #expect([issue, "non_demande", nil].allSatisfy { TextesAuGroupe.annonce($0) == nil })
    }

    @MainActor
    @Test func lApprobationDitQueLeMessagePart() async throws {
        let service = ServiceSimule(delai: .zero)
        for (contrat, dit) in [(VersionContrat.plancher, false), (.accueilAuGroupe, true)] {
            let etat = EtatComptesCS()
            await etat.charger(service, residence(contrat))
            let compte = try #require(etat.comptes.first)
            let annonce = try await etat.valider(compte, accueil: AccueilArrivant(), service, residence(contrat))
            let phrase = try #require(TextesAuGroupe.annonce("programme")).texte
            #expect(annonce?.texte.contains(phrase) == dit)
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
        #expect(try magasin.bailleur().allSatisfy { $0.bienvenuePubliee == nil }, "la gestion du bailleur l'ignore")
    }
}
