// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import Testing

@testable import CoproFirst

private let route = "/auth/demande-suppression"

/// La résidence inventée, au contrat dit.
private func residence(_ contrat: VersionContrat = .suppressionImmediate) -> Installation {
    var residence = ServiceSimule.residence
    residence.versionContrat = contrat.description
    return residence
}

private func serveurDeSuppression(_ rendue: String = FixturesSuppressionCompte.compteEfface) -> ServeurParMethode {
    ServeurParMethode([
        "GET \(route)": (.ok, FixturesSuppressionCompte.etatImmediat), "POST \(route)": (.created, rendue),
    ])
}

/// L'effacement immédiat du compte (#875, coprofirst#4291, contrat 4.39.0) : ce qui part, ce qui s'affiche.
struct SuppressionImmediateTests {
    private func envoye(_ saisie: SaisieSuppression) async throws -> NSDictionary {
        let serveur = serveurDeSuppression()
        _ = try await ServiceAPI(transport: { _ in serveur }).demanderSuppression(saisie, dans: residence())
        let corps = try #require(serveur.corps(de: "POST \(route)"))
        return try #require(try JSONSerialization.jsonObject(with: corps) as? NSDictionary)
    }

    @Test func lEffacementImmediatSAnnonceALaLectureEtALEnvoi() async throws {
        let serveur = serveurDeSuppression()
        let etat = try await ServiceAPI(transport: { _ in serveur }).etatSuppression(residence())
        #expect(serveur.parametres(de: "GET \(route)") == ["effacement_immediat": "true"])
        #expect(etat.immediat && etat.demande == nil)
        #expect(etat.raisons.map(\.code) == ["vente", "depart_locataire", "autre"])
        #expect(etat.raisons.map(\.libelle) == ["Vente", "Départ du locataire", "Autre"])
        let complet = SaisieSuppression(
            motDePasse: "secret", motif: "Je déménage", raison: "depart_locataire", immediat: true)
        #expect(
            try await envoye(complet) == [
                "mot_de_passe": "secret", "motif": "Je déménage", "effacement_immediat": true,
                "raison": "depart_locataire",
            ])
        #expect(
            try await envoye(.init(motDePasse: "secret", immediat: true))
                == ["mot_de_passe": "secret", "effacement_immediat": true], "ni raison ni commentaire : facultatifs")
    }

    /// Sous la porte, rien de neuf ne part et rien de neuf ne se dit.
    @Test func uneInstallationAnterieureGardeLaDemande() async throws {
        let serveur = serveurDeSuppression(FixturesSuppressionCompte.demande)
        let service = ServiceAPI(transport: { _ in serveur })
        let etat = try await service.etatSuppression(residence(.plancher))
        #expect(serveur.parametres(de: "GET \(route)").isEmpty)
        #expect(!etat.immediat && etat.raisons.isEmpty)
        #expect(
            try await envoye(.init(motDePasse: "secret", motif: "Vente", raison: "vente", immediat: etat.immediat))
                == ["mot_de_passe": "secret", "motif": "Vente"])
    }

    @Test func uneRaisonInconnueDeLAppNeSeProposePas() throws {
        let servi = FixturesSuppressionCompte.etatImmediat.replacingOccurrences(of: #""autre""#, with: #""neuve""#)
        let etat = EtatSuppressionCompte(
            try Relecture.generee(Components.Schemas.EtatDemandeSuppression.self, json: servi), immediat: true)
        #expect(etat.raisons.map(\.code) == ["vente", "depart_locataire"])
    }

    /// Seul `compte_efface` lu ferme la session.
    @Test func lIssueSeLitDansLaReponse() throws {
        #expect(IssueSuppression(try FixturesSuppressionCompte.traitee(efface: true)) == .efface)
        #expect(IssueSuppression(try FixturesSuppressionCompte.traitee(efface: false)) == .conserve)
        #expect(IssueSuppression(try FixturesSuppressionCompte.demandeLue()) == .demandee)
    }

    @Test func leRefusDuServeurGardeSaPhrase() async throws {
        let phrase = FixturesSuppressionCompte.dernierAdministrateur
        let refus = ServeurParMethode(["POST \(route)": (.badRequest, #"{"detail": "\#(phrase)"}"#)])
        await #expect(throws: ErreurService.refus(.init(phrase: phrase))) {
            _ = try await ServiceAPI(transport: { _ in refus })
                .demanderSuppression(.init(motDePasse: "secret", immediat: true), dans: residence())
        }
    }
}

/// Le compte effacé : l'appareil l'oublie, sans une requête de plus.
@MainActor
struct CompteSupprimeTests {
    private let serveur = serveurDeSuppression()
    private let reglages = UserDefaults(suiteName: "suppression-\(UUID().uuidString)") ?? .standard
    private let coffre = CoffreEnMemoire()
    private let centre = CentreSimule(.accordee)
    private let canal = CanalSimule(jointe: true)
    private let ici = residence()

    @Test func toutCeQueLAppareilGardaitPartSansUneRequete() async throws {
        let serveur = serveur
        let canal = canal
        let disque = MagasinDeTest()
        defer { disque.nettoyer() }
        let lectures = disque.magasin()
        let parcours = Parcours(
            service: ServiceAPI(transport: { _ in serveur }, lectures: lectures),
            connues: InstallationsConnues(reglages: reglages, coffre: coffre))
        parcours.ouvrir(ici)
        let push = NotificationsPush(
            centre: centre, reglages: reglages, environnement: .developpement, relais: .allumeAuPlancher,
            avertissements: CoffreDAvertissement(CoffreEnMemoire()))
        await push.attacher(parcours)
        let montre = LiaisonsMontre(
            canal: { canal }, service: ServiceAPI(transport: { _ in serveur }),
            gardees: MontresGardees(reglages: reglages), active: true)
        await parcours.abonner(montre)
        await auCalme()

        parcours.connues.retenirIdentifiant("resident@example.com", pour: ici)
        parcours.connues.noter(
            ProfilResidence(statut: "locataire", roles: ["résident"], libelleLogement: "Bât. A"), pour: ici)
        parcours.connues.noterFaceIDProposee(ici)
        montre.gardees.garder(7, pour: ici)
        let abonnement = push.abonnements.abonnement(pour: ici)
        CompteurNonLues.partage.noter(3, pour: ici)
        parcours.audience.oublier()
        lectures.garder(Data("le fil".utf8), type: "application/json", cle: "get_flux /flux", de: ici.hote)
        try #require(!disque.fichiers.isEmpty)
        let avant = serveur.routes

        await parcours.compteSupprime(ici)
        // Une lecture partie avant l'effacement, refusée après lui.
        parcours.sessionRefusee(ici.hote)
        await auCalme()

        #expect(serveur.routes == avant, "plus de session : aucune requête ne part")
        #expect(parcours.ouverte == nil && parcours.chemin.isEmpty)
        #expect(parcours.avis == TextesSuppressionCompte.supprime, "et non « votre session a expiré »")
        #expect(parcours.connues.liste.map(\.hote) == [ici.hote], "la résidence reste connue")
        #expect(parcours.reconnue?.profil == nil && parcours.connues.liste.first?.profil == nil)
        #expect(parcours.connues.identifiant(ici) == nil && !parcours.connues.faceIDProposee(ici))
        #expect(
            InstallationsConnues(reglages: reglages, coffre: coffre).liste.first?.profil == nil,
            "rien ne revient au lancement suivant")
        #expect(push.abonnements.existant(pour: ici) == nil)
        #expect(centre.abonnementsEffaces == [abonnement], "les notifications affichées partent")
        #expect(montre.gardees.id(pour: ici) == nil)
        #expect(canal.transmis.last == .effacement(adresse: ici.adresse), "la montre et sa complication s'effacent")
        #expect(CompteurNonLues.partage.nombre(ici) == 0)
        // Par LA porte qui emporte aussi le jeton du Trousseau et celui de l'extension (`oublierCeQuiEstGarde`).
        #expect(disque.fichiers.isEmpty, "la dernière lecture, gardée pour le hors-ligne")
    }

    @Test func laSessionSimuleeSeFermeSansLeServeur() async {
        let service = ServiceSimule(delai: .zero)
        let parcours = Parcours(service: service, connues: InstallationsConnues(reglages: reglages, coffre: coffre))
        parcours.ouvrir(ici)
        service.garder(ici)
        await parcours.compteSupprime(ici)
        #expect(!service.aUneSessionGardee(ici) && !service.aUneSessionOuverte(ici), "Face ID ne rouvre rien")
    }

    /// Attend que plus aucune requête ne parte (trois lectures égales, à 100 ms).
    private func auCalme() async {
        var (vues, egales) = (-1, 0)
        for _ in 0..<50 where egales < 3 {
            try? await Task.sleep(for: .milliseconds(100))
            let nombre = serveur.routes.count
            egales = nombre == vues ? egales + 1 : 0
            vues = nombre
        }
    }
}
