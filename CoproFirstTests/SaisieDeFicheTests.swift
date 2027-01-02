// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import Testing

@testable import CoproFirst

// #924 (coprofirst#4414) — une fiche renommée pouvait rester liée à l'inscrit d'avant sans que rien ne le dise, et les
// résidents voyaient la photo d'un autre. Ce qui se prouve : la question se pose avant l'envoi, ou après s'il le faut ;
// « Délier » part ; et une requête sans réponse ne retient pas l'enregistrement.
// Alix Exemple (n° 7), Basile Fictif : personnes inventées, celles de `FixturesAnnuaireCS`.

@MainActor
private final class Serveur {
    var envoyees: [MembreConseil] = []
    var gardees: [Int?] = []
    var questions = 0
    /// Ce que le rapprochement répond ; `nil` : le réseau est tombé.
    var trouve: Rapprochement?
    /// Ce que l'enregistrement fait du lien.
    var retient: (LienInscrit) -> LienInscrit = { $0 }
    var refus: ErreurService?

    func fiche(_ membre: MembreConseil, attente: Duration = .seconds(60)) -> SaisieDeFiche<MembreConseil> {
        SaisieDeFiche(
            membre, attente: attente,
            rapprocher: { _ in
                self.questions += 1
                guard let trouve = self.trouve else { throw ErreurService.horsLigne }
                return trouve
            },
            envoyer: { membre in
                if let refus = self.refus { throw refus }
                self.envoyees.append(membre)
                var retenue = membre
                retenue.id = membre.id ?? 41
                retenue.lien = self.retient(membre.lien)
                return retenue
            },
            garder: { self.gardees.append($0.id) })
    }
}

private func alixRenommee(_ fiche: SaisieDeFiche<MembreConseil>) async {
    await MainActor.run {
        fiche.membre.prenom = "Basile"
        fiche.frappe(.prenom)
        fiche.membre.nom = "Fictif"
        fiche.frappe(.nom)
    }
}

private let alix = MembreConseil(
    id: 31, prenom: "Alix", nom: "Exemple", lien: .init(userId: 7, inscrit: "Alix Exemple"), nomServi: "Alix Exemple")

@MainActor
@Suite struct SaisieDeFicheTests {
    private let serveur = Serveur()

    @Test func uneFicheRenommeeDemandeAvantDePartir() async throws {
        serveur.trouve = Rapprochement(aRevoir: true)
        let fiche = serveur.fiche(alix)
        await alixRenommee(fiche)
        #expect(await !fiche.enregistrer(), "la feuille reste ouverte")
        let demande = try #require(fiche.demande)
        #expect(demande == .init(fiche: "Basile Fictif", inscrit: "Alix Exemple", enregistree: false))
        #expect(serveur.envoyees.isEmpty, "rien n'est parti")
        #expect(serveur.questions == 1, "la question de la frappe, sans attendre sa pause")

        fiche.revenirALaFiche(demande)
        #expect(fiche.avertissement == nil, "rien d'enregistré, rien à dire")
        fiche.delier()
        #expect(await fiche.enregistrer(), "délié : plus rien à trancher")
        let envoyee = try #require(serveur.envoyees.first)
        #expect(envoyee.lien == LienInscrit(retire: true))
        #expect(Components.Schemas.MembreCSIn(envoyee).lienRetire == true)
        #expect(Components.Schemas.MembreCSIn(envoyee).userId == nil)
    }

    @Test func garderLeLienEnregistreSansRedemander() async throws {
        serveur.trouve = Rapprochement(aRevoir: true)
        serveur.retient = { .init(userId: $0.userId, inscrit: "Alix Exemple", aRevoir: true, garde: $0.garde) }
        let fiche = serveur.fiche(alix)
        await alixRenommee(fiche)
        _ = await fiche.enregistrer()
        #expect(await fiche.garderLeLien(try #require(fiche.demande)))
        #expect(serveur.envoyees.map(\.lien.userId) == [7])
        fiche.membre.nom = "Fictive"
        fiche.frappe(.nom)
        #expect(!fiche.membre.lien.garde, "gardé pour ce nom-là, pas pour le suivant")
    }

    /// Le rapprochement n'a pas répondu : c'est l'enregistrement qui révèle le lien.
    @Test func unLienReveleALEnregistrementSeTrancheApres() async throws {
        serveur.retient = { .init(userId: $0.userId, inscrit: "Alix Exemple", aRevoir: $0.userId != nil) }
        var neuve = alix
        neuve.id = nil
        let fiche = serveur.fiche(neuve)
        await alixRenommee(fiche)
        #expect(await !fiche.enregistrer())
        let demande = try #require(fiche.demande)
        #expect(demande.enregistree)
        #expect(serveur.envoyees.count == 1)

        fiche.demande = nil
        fiche.revenirALaFiche(demande)
        #expect(fiche.avertissement == TextesAnnuaireCS.resteLiee("Alix Exemple"))
        #expect(fiche.membre.id == 41, "la fiche neuve a son numéro : un second envoi ne l'ajoute pas")
        fiche.delier()
        #expect(fiche.avertissement == nil)
        #expect(await fiche.enregistrer())
        #expect(serveur.envoyees.last?.id == 41)
    }

    @Test func garderUnLienDejaEnregistreNeRenvoieRien() async throws {
        serveur.retient = { .init(userId: $0.userId, inscrit: "Alix Exemple", aRevoir: true) }
        let fiche = serveur.fiche(alix)
        await alixRenommee(fiche)
        _ = await fiche.enregistrer()
        #expect(await fiche.garderLeLien(try #require(fiche.demande)))
        #expect(serveur.envoyees.count == 1)
        #expect(serveur.gardees == [31])
    }

    /// Un lien déjà à revoir à la lecture : corriger l'étage ou le courriel n'en parle pas.
    @Test func unLienTrouveAinsiNeSeRedemandePas() async throws {
        var ancienne = alix
        (ancienne.prenom, ancienne.nom, ancienne.lien.aRevoir) = ("Basile", "Fictif", true)
        let lue = try #require(ConseilCS(membres: [ancienne]).lue().membres.first)
        #expect(await serveur.fiche(lue).enregistrer())
        #expect(serveur.envoyees.count == 1)
    }

    @Test func unRefusSeDitEtNeDemandeRien() async {
        serveur.refus = .refus(.init(phrase: "Un interlocuteur sans téléphone."))
        let fiche = serveur.fiche(alix)
        #expect(await !fiche.enregistrer())
        #expect(fiche.erreur == "Un interlocuteur sans téléphone.")
        serveur.refus = nil
        #expect(await fiche.enregistrer())
        #expect(fiche.erreur == nil)
    }

    /// Une requête qui ne répond jamais, et ne s'interrompt pas : l'enregistrement part quand même.
    @Test func uneQuestionSansReponseNeRetientPasLEnregistrement() async {
        var bloquee: CheckedContinuation<Void, Never>?
        var envois = 0
        let fiche = SaisieDeFiche(
            alix, attente: .milliseconds(20),
            rapprocher: { _ in
                await withCheckedContinuation { bloquee = $0 }
                return Rapprochement()
            },
            envoyer: { envois += 1; return $0 }, garder: { _ in })
        await alixRenommee(fiche)
        #expect(await fiche.enregistrer())
        #expect(envois == 1)
        bloquee?.resume()
    }
}

@MainActor
@Suite struct LiensDeLAnnuaireTests {
    private let service = ServiceSimule(delai: .zero)
    private let ici = ServiceSimule.residence

    /// Le contrat porte l'inscrit, son nom et « à revoir » ; l'enregistrement garde nos décisions, pas nos liens.
    @Test func laReponseRendLesLiensEtGardeLesDecisions() {
        let envoyee = ConseilCS(membres: [
            MembreConseil(id: 1, lien: .init(retire: true)), MembreConseil(id: 2, lien: .init(userId: 7, garde: true)),
        ])
        let servie = ConseilCS(membres: [
            MembreConseil(id: 1),
            MembreConseil(id: 2, lien: .init(userId: 9, inscrit: "Céleste Inventé", aRevoir: true)),
        ])
        #expect(servie.retenue(de: envoyee).membres.map(\.lien) == [
            .init(retire: true), .init(userId: 9, inscrit: "Céleste Inventé", aRevoir: true, garde: true),
        ])
        #expect(servie.lue().membres.map(\.lien.garde) == [false, true])
    }

    @Test func uneFicheSePoseASonNumero() {
        var conseil = ConseilCS(membres: [MembreConseil(id: 1), MembreConseil(id: 2)])
        #expect(conseil.poser(MembreConseil(id: 2, nom: "Exemple")) == 1)
        #expect(conseil.poser(MembreConseil(nom: "Fictif")) == 2)
        #expect(conseil.membres.map(\.nom) == [nil, "Exemple", "Fictif"])
    }

    /// L'API simulée répond comme le serveur, du conseil comme du syndic.
    @Test func lApiSimuleeTientLesLiens() async throws {
        let etat = EtatAnnuaireCS()
        await etat.charger(service, ici)
        #expect(etat.conseil.valeur?.membres.map(\.lien.inscrit) == ["Alix EXEMPLE", nil, "Céleste INVENTÉ"])

        let neuve = try await etat.enregistrer(MembreSyndic(prenom: "Alix", nom: "Exemple"), service, ici)
        #expect(neuve.id != nil && neuve.lien.userId == 7, "une fiche neuve se relie")
        var deliee = neuve
        deliee.lien = .init(retire: true)
        #expect(try await etat.enregistrer(deliee, service, ici).lien == .init(retire: true), "« Délier » tient")
        #expect(etat.syndic.valeur?.membres.count == 3, "la même fiche, à sa place")

        var renommee = try #require(etat.conseil.valeur?.membres.first)
        (renommee.prenom, renommee.nom) = ("Basile", "Fictif")
        let retenue = try await etat.enregistrer(renommee, service, ici)
        #expect(retenue.lien.aTrancher)
        etat.garderLeLien(retenue)
        #expect(etat.conseil.valeur?.membres.first?.lien.aTrancher == false)
    }

    @Test func leNomDeLInscritSeLit() {
        #expect(TextesAnnuaireCS.inscritLie("Alix Exemple") == "Inscrit lié : Alix Exemple")
        #expect(TextesAnnuaireCS.inscritLie(nil) == "Inscrit lié")
    }
}
