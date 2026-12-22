// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

@testable import CoproFirst
import Foundation
import Testing

/// L'administrateur sans passkey (#742) : le drapeau servi au-dessus du plancher, la porte
/// qu'il ferme, et la relecture du compte qui la lève.
@Suite struct PasskeyAEnregistrerTests {
    @Test func leDrapeauSeRelitDansLeCorpsServi() {
        #expect(PasskeyAEnregistrer.lu(corps: Data(FixturesCompte.sansPasskey.utf8)) == true)
        #expect(PasskeyAEnregistrer.lu(corps: Data(FixturesCompte.avecPasskey.utf8)) == false)
    }

    /// Absent (installation antérieure à v4.17.0), illisible ou sans corps : aucune porte.
    @Test func unDrapeauNonServiNeFermeRien() {
        #expect(PasskeyAEnregistrer.lu(corps: Data(#"{"id": 11}"#.utf8)) == nil)
        #expect(PasskeyAEnregistrer.lu(corps: Data(#"{"passkey_a_enregistrer": "oui"}"#.utf8)) == nil)
        #expect(PasskeyAEnregistrer.lu(corps: Data("pas du JSON".utf8)) == nil)
        #expect(PasskeyAEnregistrer.lu(corps: nil) == nil)
    }

    /// Le mot de passe temporaire passe devant : le serveur admet son changement d'abord.
    @Test func laPorteDuMotDePassePasseDevant() {
        var profil = ServiceSimule().profilSimule
        #expect(profil.porte == nil)
        profil.passkeyAEnregistrer = true
        #expect(profil.porte == .passkey)
        profil.motDePasseAChanger = true
        #expect(profil.porte == .motDePasse)
        profil.passkeyAEnregistrer = nil
        #expect(profil.porte == .motDePasse)
    }

    /// Un profil gardé au coffre avant #742 se relit, sans drapeau : aucune porte.
    @Test func unProfilGardeAvantSeRelit() throws {
        var garde = ServiceSimule().profilSimule
        garde.passkeyAEnregistrer = true
        var json = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(garde)) as? [String: Any])
        json.removeValue(forKey: "passkeyAEnregistrer")
        let relu = try JSONDecoder().decode(ProfilResidence.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(relu.passkeyAEnregistrer == nil)
        #expect(relu.porte == nil)
    }

    /// La connexion fraîche mène droit à la porte ; la passkey enregistrée sur le site, la
    /// relecture du compte la lève.
    @MainActor
    @Test func laRelectureDuCompteLeveLaPorte() async throws {
        let reglages = try #require(UserDefaults(suiteName: "tests.\(UUID().uuidString)"))
        let service = ServiceSimule(delai: .milliseconds(1))
        service.exigerLaPasskey()
        let parcours = Parcours(
            service: service, connues: InstallationsConnues(reglages: reglages, coffre: CoffreEnMemoire()))

        await parcours.ouvrirApresLeCompte(ServiceSimule.residence)
        #expect(parcours.ouverteAJour?.profil?.porte == .passkey, "la porte, dès l'ouverture")

        await parcours.rafraichirProfil()
        #expect(parcours.ouverteAJour?.profil?.porte == .passkey, "rien d'enregistré : la porte reste")

        service.enregistrerLaPasskeySurLeSite()
        await parcours.rafraichirProfil()
        #expect(parcours.ouverteAJour?.profil?.porte == nil, "le drapeau tombé, la résidence s'ouvre")
    }

    /// La page du site est celle de l'installation, hors du menu.
    @Test func laPageDuSiteEstCelleDeLInstallation() throws {
        let residence = try #require(URL(string: "https://residence.example.com"))
        let adresse = CheminDuSite.adresse(chemin: CheminDuSite.passkeyObligatoire, sur: residence)
        #expect(adresse.absoluteString == "https://residence.example.com/auth/passkey-obligatoire")
    }
}
