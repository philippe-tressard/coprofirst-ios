// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

@testable import CoproFirst
import Foundation
import Testing

/// La revue des moyens d'entrer après une réinitialisation, et le compte sans mot de passe (#868).
@Suite struct MoyensDEntreeTests {
    private let residence = Installation(
        adresse: URL(string: "https://moyens.test")!, nom: "Résidence", aUnLogo: false,
        versionContrat: VersionContrat.moyensDEntree.description)

    private var compteRelu: String {
        FixturesCompte.avecPasskey.replacingOccurrences(
            of: #""passkey_a_enregistrer": false"#,
            with: #""moyens_a_revoir": false, "sans_mot_de_passe": true"#)
    }

    @MainActor
    private func parcours(_ service: ServiceSimule) throws -> Parcours {
        let reglages = try #require(UserDefaults(suiteName: "tests.\(UUID().uuidString)"))
        return Parcours(
            service: service, connues: InstallationsConnues(reglages: reglages, coffre: CoffreEnMemoire()))
    }

    @Test func lesDeuxServicesPortentLaRevue() {
        let _: any ServiceMoyensDEntree = ServiceAPI()
        let _: any ServiceMoyensDEntree = ServiceSimule()
    }

    /// Les passkeys, puis les comptes liés ; au même numéro, deux clés.
    @Test func lesDeuxListesSeLisentDansLOrdre() async throws {
        let serveur = ServeurParMethode([
            "GET /auth/passkeys": (.ok, FixturesMoyens.passkeys),
            "GET /auth/identites": (.ok, FixturesMoyens.identites),
        ])
        let moyens = try await ServiceAPI(transport: { _ in serveur }).moyensDEntree(residence)
        #expect(moyens.map(\.id) == ["passkey-3", "identite-3"])
        #expect(moyens == (try FixturesMoyens.lus()))
        #expect(TextesMoyens.titre(moyens[1]) == "Compte Google")
        #expect(TextesMoyens.usage(moyens[1]) == "Pas encore utilisé")
        #expect(TextesMoyens.usage(moyens[0]).hasPrefix("Dernière connexion : "))
    }

    /// Les deux ou rien : le serveur refuse une réponse qui ne couvre pas tout.
    @Test func uneListeIllisibleNeMontreRien() async {
        let serveur = ServeurParMethode(["GET /auth/passkeys": (.ok, FixturesMoyens.passkeys)])
        await #expect(throws: ErreurService.self) {
            try await ServiceAPI(transport: { _ in serveur }).moyensDEntree(residence)
        }
    }

    @Test func chaqueLigneSeGardeOuSeRetire() async throws {
        let serveur = ServeurParMethode(["POST /auth/moyens-d-entree/revue": (.ok, compteRelu)])
        let moyens = try FixturesMoyens.lus()
        let profil = try await ServiceAPI(transport: { _ in serveur }).repondreAuxMoyens(
            motDePasse: "nouveau-2026", garder: [moyens[0]], retirer: [moyens[1]], dans: residence)
        let corps = try #require(serveur.corps(de: "POST /auth/moyens-d-entree/revue"))
        let envoye = try #require(try JSONSerialization.jsonObject(with: corps) as? [String: Any])
        #expect(envoye["mot_de_passe"] as? String == "nouveau-2026")
        let garder = try #require(envoye["garder"] as? [[String: Any]])
        let retirer = try #require(envoye["retirer"] as? [[String: Any]])
        #expect(garder.map { $0["genre"] as? String } == ["passkey"])
        #expect(retirer.map { $0["genre"] as? String } == ["identite"])
        #expect(retirer.first?["id"] as? Int == 3)
        #expect(profil.moyensARevoir == false)
        // Le compte relu dit aussi s'il n'a pas de mot de passe, et où envoyer le lien.
        #expect(profil.courrielSansMotDePasse == "camille.exemple@example.com")
    }

    @Test func unRefusDitLaPhraseDuServeur() async throws {
        let serveur = ServeurParMethode([
            "POST /auth/moyens-d-entree/revue": (.forbidden, #"{"detail": "Cette liste a changé."}"#)
        ])
        do {
            _ = try await ServiceAPI(transport: { _ in serveur }).repondreAuxMoyens(
                motDePasse: "x", garder: [], retirer: [], dans: residence)
            Issue.record("le refus devait lever")
        } catch {
            #expect(ErreurService.depuis(error).phrase == "Cette liste a changé.")
        }
    }

    @MainActor
    @Test func laConnexionPoseLaPorteEtPlusTardLaLeve() async throws {
        let service = ServiceSimule(delai: .milliseconds(1))
        service.profilSimule.moyensARevoir = true
        let parcours = try parcours(service)

        await parcours.ouvrirApresLeCompte(ServiceSimule.residence)
        #expect(parcours.porteDuCompte == .moyens)

        parcours.moyensARevoir = nil
        await parcours.rafraichirProfil()
        #expect(parcours.porteDuCompte == nil, "« Plus tard » : une relecture ne la repose pas")

        await parcours.ouvrirApresLeCompte(ServiceSimule.residence)
        #expect(parcours.porteDuCompte == .moyens, "elle revient à la connexion suivante")
    }

    /// Une session gardée reprise n'est pas une connexion : rien ne se demande.
    @MainActor
    @Test func uneRepriseNeLaPosePas() async throws {
        let service = ServiceSimule(delai: .milliseconds(1))
        service.profilSimule.moyensARevoir = true
        let parcours = try parcours(service)

        parcours.ouvrir(ServiceSimule.residence)
        await parcours.rafraichirProfil()
        #expect(parcours.porteDuCompte == nil)
    }

    /// Les portes que le serveur tient passent devant ; répondu ailleurs, la revue tombe.
    @MainActor
    @Test func lesPortesDuServeurPassentDevant() async throws {
        let service = ServiceSimule(delai: .milliseconds(1))
        service.profilSimule.moyensARevoir = true
        service.profilSimule.motDePasseAChanger = true
        let parcours = try parcours(service)

        await parcours.ouvrirApresLeCompte(ServiceSimule.residence)
        #expect(parcours.porteDuCompte == .motDePasse)

        service.profilSimule.motDePasseAChanger = false
        service.profilSimule.moyensARevoir = false
        await parcours.rafraichirProfil()
        #expect(parcours.porteDuCompte == nil)
    }
}
