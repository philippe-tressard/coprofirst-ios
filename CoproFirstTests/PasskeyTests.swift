// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import Testing

@testable import CoproFirst

// La connexion par passkey (#725) : les formes échangées avec le serveur, la porte, le
// domaine, et la cérémonie entière par le client généré, l'appareil remplacé.

private let hote = "5hostachy.fr"
private let residence = Installation(
    adresse: URL(string: "https://\(hote)") ?? URL(filePath: "/"), nom: "Résidence d'essai", aUnLogo: false,
    versionContrat: VersionContrat.passkeys.description)

/// Le défi tel que `options_de_connexion` le sert (`options_to_json_dict` de py_webauthn).
private func defiServi(rpId: String = hote) -> String {
    #"""
    {"challenge": "AAECAwQFBgcICQ", "timeout": 60000, "rpId": "\#(rpId)", "allowCredentials": [],
     "userVerification": "required"}
    """#
}

let compteServiALEntree = #"""
    {"id": 5, "prenom": "Alix", "nom": "Modèle", "email": "alix@example.com",
     "statut": "admin_technique", "role": "admin", "roles": ["admin"], "actif": true,
     "onboarding_complete": true, "onboarding_etape": 4, "preferences_notifications": "{}",
     "cree_le": "2026-01-01T10:00:00", "nom_affiche": "Alix MODÈLE", "nom_aide_affiche": ""}
    """#

/// L'appareil d'un test : il signe sans feuille, et retient le défi reçu.
private final class AppareilDeTest: PresentateurPasskey, @unchecked Sendable {
    private let verrou = NSLock()
    private var recus: [DefiDeConnexion] = []
    var defis: [DefiDeConnexion] { verrou.withLock { recus } }
    let issue: ErreurPasskey?

    init(issue: ErreurPasskey? = nil) { self.issue = issue }

    func presenter(_ defi: DefiDeConnexion) async throws -> AssertionPasskey {
        verrou.withLock { recus.append(defi) }
        if let issue { throw issue }
        return AssertionPasskey(
            identifiant: Data([0xFB, 0xFF, 0x00]), clientDataJSON: Data(#"{"type":"webauthn.get"}"#.utf8),
            authenticatorData: Data([1, 2, 3]), signature: Data([4, 5, 6]), userHandle: Data([7]))
    }
}

// MARK: - Les formes échangées

@Test func lesOctetsVoyagentEnBase64urlSansBourrage() {
    #expect(Base64URL.encoder(Data([0xFB, 0xFF, 0x00])) == "-_8A")
    #expect(Base64URL.encoder(Data([0x01])) == "AQ")
    #expect(Base64URL.decoder("-_8A") == Data([0xFB, 0xFF, 0x00]))
    #expect(Base64URL.decoder("AQ") == Data([0x01]))
    #expect(Base64URL.decoder("pas du base64 !") == nil)
}

@Test func leDefiServiSeLitAvecSonDomaine() throws {
    let defi = try DefiDeConnexion.lu(json: Data(defiServi().utf8), pour: hote)
    #expect(defi.defi == Data(0...9))
    #expect(defi.rpId == hote)
}

/// 🔴 Un serveur qui demanderait la passkey d'un AUTRE domaine rejouerait la réponse signée
/// chez lui : refusée avant que l'appareil ne signe.
@Test func unDefiPourUnAutreDomaineEstRefuse() {
    #expect(throws: ErreurPasskey.autreDomaine) {
        try DefiDeConnexion.lu(json: Data(defiServi(rpId: "autre.example.com").utf8), pour: hote)
    }
    #expect(throws: ErreurPasskey.impossible) {
        try DefiDeConnexion.lu(json: Data(#"{"rpId": "5hostachy.fr"}"#.utf8), pour: hote)
    }
}

@Test func laReponseALaFormeDeToJSONDuNavigateur() throws {
    let signee = AssertionPasskey(
        identifiant: Data([0xFB, 0xFF, 0x00]), clientDataJSON: Data([0x01]), authenticatorData: Data([0x02]),
        signature: Data([0x03]), userHandle: nil)
    let json = try #require(try JSONSerialization.jsonObject(with: signee.json()) as? [String: Any])
    #expect(json["id"] as? String == "-_8A")
    #expect(json["rawId"] as? String == "-_8A")
    #expect(json["type"] as? String == "public-key")
    let reponse = try #require(json["response"] as? [String: Any])
    #expect(reponse["clientDataJSON"] as? String == "AQ")
    #expect(reponse["authenticatorData"] as? String == "Ag")
    #expect(reponse["signature"] as? String == "Aw")
    #expect(reponse["userHandle"] == nil, "absent quand l'appareil n'en donne pas")
}

// MARK: - Où elle s'offre

@Test func laPasskeyNeSOffreQuAuDomaineInscritEtAuContratQuiLaSert() {
    #expect(PasskeysDeLApp.voie(residence) == .native)
    var ancienne = residence
    ancienne.versionContrat = VersionContrat.plancher.description
    #expect(PasskeysDeLApp.voie(ancienne) == .aucune, "sous la porte : le bouton ne s'offre pas")
    var ailleurs = residence
    ailleurs.adresse = URL(string: "https://residence.example.com") ?? ailleurs.adresse
    #expect(PasskeysDeLApp.voie(ailleurs) != .native, "un domaine que les droits ne déclarent pas")
}

/// Les domaines de l'app et les `webcredentials:` des droits sont la même liste : un domaine
/// ajouté d'un côté seul offrirait un bouton qu'iOS refuse, ou tairait une passkey possible.
/// S'y ajoute le domaine du retour du navigateur (#804), où aucune passkey ne se présente.
@Test func lesDomainesSontCeuxDesDroits() throws {
    let projet = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "project.yml")
    let declares = try String(contentsOf: projet, encoding: .utf8).split(separator: "\n")
        .compactMap { ligne -> String? in
            let texte = ligne.trimmingCharacters(in: .whitespaces)
            guard texte.hasPrefix("- webcredentials:") else { return nil }
            return String(texte.dropFirst("- webcredentials:".count))
        }
    #expect(!declares.isEmpty, "aucun webcredentials lu : la lecture ne prouve rien")
    #expect(Set(declares) == PasskeysDeLApp.domaines.union([RetourDeConnexion.hote]))
    #expect(!PasskeysDeLApp.domaines.contains(RetourDeConnexion.hote))
}

// MARK: - La cérémonie, par le client généré

@Test func laPasskeyOuvreLaSessionCommeLeSite() async throws {
    let serveur = ServeurParMethode([
        "POST /auth/passkeys/connexion/defi": (.ok, defiServi()),
        "POST /auth/passkeys/connexion": (.ok, compteServiALEntree),
    ])
    let appareil = AppareilDeTest()
    let service = ServiceAPI(transport: { _ in serveur }, presentateur: appareil)
    let email = try await service.connecterParPasskey(residence)
    #expect(email == "alix@example.com")
    #expect(serveur.routes == ["POST /auth/passkeys/connexion/defi", "POST /auth/passkeys/connexion"])
    #expect(appareil.defis.map(\.rpId) == [hote])
    let corps = try #require(serveur.corps(de: "POST /auth/passkeys/connexion"))
    let envoye = try #require(try JSONSerialization.jsonObject(with: corps) as? [String: Any])
    let reponse = try #require(envoye["reponse"] as? [String: Any])
    #expect(reponse["id"] as? String == "-_8A")
    #expect((reponse["response"] as? [String: Any])?["userHandle"] as? String == "Bw")
}

@Test func unDefiPourUnAutreDomaineNeVaPasJusquALAppareil() async {
    let serveur = ServeurParMethode([
        "POST /auth/passkeys/connexion/defi": (.ok, defiServi(rpId: "autre.example.com"))
    ])
    let appareil = AppareilDeTest()
    let service = ServiceAPI(transport: { _ in serveur }, presentateur: appareil)
    await #expect(throws: ErreurPasskey.autreDomaine) { try await service.connecterParPasskey(residence) }
    #expect(appareil.defis.isEmpty)
    #expect(serveur.routes == ["POST /auth/passkeys/connexion/defi"])
}

@Test func uneFeuilleFermeeNEnvoieRien() async {
    let serveur = ServeurParMethode(["POST /auth/passkeys/connexion/defi": (.ok, defiServi())])
    let service = ServiceAPI(transport: { _ in serveur }, presentateur: AppareilDeTest(issue: .annulee))
    await #expect(throws: ErreurPasskey.annulee) { try await service.connecterParPasskey(residence) }
    #expect(serveur.routes == ["POST /auth/passkeys/connexion/defi"])
}

/// Un 401 dit une passkey refusée, avec la phrase du serveur — pas une session expirée.
@Test func unePasskeyRefuseeSeDitParLaPhraseDuServeur() async {
    let serveur = ServeurParMethode([
        "POST /auth/passkeys/connexion/defi": (.ok, defiServi()),
        "POST /auth/passkeys/connexion": (.unauthorized, #"{"detail": "Passkey non reconnue."}"#),
    ])
    let service = ServiceAPI(transport: { _ in serveur }, presentateur: AppareilDeTest())
    await #expect(throws: ErreurService.refus(.init(phrase: "Passkey non reconnue."))) {
        try await service.connecterParPasskey(residence)
    }
    #expect(!serveur.routes.contains("POST /auth/refresh"), "une passkey refusée ne renouvelle rien")
}

@Test func sousLaPorteRienNePart() async {
    let serveur = ServeurParMethode([:])
    var ancienne = residence
    ancienne.versionContrat = VersionContrat.plancher.description
    let service = ServiceAPI(transport: { _ in serveur }, presentateur: AppareilDeTest())
    await #expect(throws: ErreurPasskey.impossible) { try await service.connecterParPasskey(ancienne) }
    #expect(serveur.routes.isEmpty)
}

// MARK: - Le mot de passe seul d'un administrateur qui a sa passkey

/// Le 403 de `exiger_passkey_a_la_connexion` se dit par la phrase du serveur, qui mène à la
/// passkey ; un 401 reste « identifiants incorrects », comme avant (#725).
@Test func leMotDePasseSeulDUnAdministrateurDitDUtiliserLaPasskey() async throws {
    let phrase = "Ce compte d’administrateur se connecte avec sa passkey : utilisez « Se connecter avec une passkey »."
    // La forme de `erreurs_globales.corps_du_refus` (coprofirst v4.19.0) : le code à côté de la phrase.
    let refuse = #"{"detail": "\#(phrase)", "code": "passkey_exigee_a_la_connexion"}"#
    let serveur = ServeurParMethode(["POST /auth/login": (.forbidden, refuse)])
    let garde = await GardeHote(service: ServiceAPI(transport: { _ in serveur }), connues: { [residence] })
    await #expect(throws: ErreurService.refus(.init(phrase: phrase))) {
        _ = try await garde.connecter(residence, origine: .saisie, email: "alix@example.com", motDePasse: "x")
    }
    let incorrects = #"{"detail": "Identifiants incorrects."}"#
    let identifiants = ServeurParMethode(["POST /auth/login": (.unauthorized, incorrects)])
    let autre = await GardeHote(service: ServiceAPI(transport: { _ in identifiants }), connues: { [residence] })
    await #expect(throws: ErreurService.identifiantsRefuses) {
        _ = try await autre.connecter(residence, origine: .saisie, email: "alix@example.com", motDePasse: "x")
    }
}
