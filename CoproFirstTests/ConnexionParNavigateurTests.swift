// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import AuthenticationServices
import ClientAPI
import Foundation
import HTTPTypes
import OpenAPIRuntime
import Testing

@testable import CoproFirst

// La connexion par le navigateur (#804, spec `connexion-app-par-navigateur` de coprofirst, §10 D) :
// le navigateur remplacé, le client généré. Ce qui doit tenir : rien ne part sans le retour de
// CETTE demande, l'échange part une fois, et le secret ne se lit nulle part.

private let session = "POST /auth/app/session"
private let origineOuverte = "https://residence.example.com"
private let residence = Installation(
    adresse: URL(string: origineOuverte) ?? URL(filePath: "/"), nom: "Résidence d'essai", aUnLogo: false,
    versionContrat: VersionContrat.connexionApp.description, adresseDeclaree: origineOuverte, demonstration: false)

private func iOS(_ majeure: Int, _ mineure: Int = 0) -> OperatingSystemVersion {
    OperatingSystemVersion(majorVersion: majeure, minorVersion: mineure, patchVersion: 0)
}

/// Les champs d'un fragment, tels que `URLSearchParams` les lirait.
private func champs(_ adresse: URL) -> [String: String] {
    var composants = URLComponents()
    composants.percentEncodedQuery = adresse.fragment(percentEncoded: true)
    return Dictionary((composants.queryItems ?? []).map { ($0.name, $0.value ?? "") }) { $1 }
}

/// Le retour, à la forme de la page (`URLSearchParams`) : `:` et `/` de l'émetteur y sont encodés.
private func retour(code: String? = "code-inventé", etat: String?, emetteur: String?) -> URL {
    let intacts = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789*-._")
    let paires = [("code", code), ("state", etat), ("iss", emetteur)].compactMap { nom, valeur in
        valeur?.addingPercentEncoding(withAllowedCharacters: intacts).map { "\(nom)=\($0)" }
    }
    return URL(string: "https://coprofirst.fr/app/retour#\(paires.joined(separator: "&"))") ?? URL(filePath: "/")
}

/// Le navigateur d'un test : il retient la page ouverte, et rend le retour qu'on lui dicte.
private final class NavigateurDeTest: NavigateurDeConnexion, @unchecked Sendable {
    private let verrou = NSLock()
    private var recues: [URL] = []
    var pages: [URL] { verrou.withLock { recues } }
    private let issue: @Sendable (URL) throws -> URL

    init(_ issue: @escaping @Sendable (URL) throws -> URL) { self.issue = issue }

    /// La page d'une résidence honnête : `state` rendu tel quel, `iss` à la lettre.
    static func honnete() -> NavigateurDeTest {
        NavigateurDeTest { page in retour(etat: champs(page)["state"], emetteur: origineOuverte) }
    }

    func ouvrir(_ page: URL) async throws -> URL {
        verrou.withLock { recues.append(page) }
        return try issue(page)
    }
}

/// La connexion coupée APRÈS l'envoi : la requête est partie, la réponse n'arrive jamais.
private final class ServeurQuiCoupe: ClientTransport, @unchecked Sendable {
    private let verrou = NSLock()
    private var recues = 0
    var envois: Int { verrou.withLock { recues } }

    func send(_ request: HTTPRequest, body: HTTPBody?, baseURL: URL, operationID: String) async throws
        -> (HTTPResponse, HTTPBody?) {
        verrou.withLock { recues += 1 }
        throw URLError(.networkConnectionLost)
    }
}

/// La garde d'une résidence connue : l'hôte n'est plus à confirmer.
@MainActor
private func entrer(
    _ installation: Installation = residence, _ transport: any ClientTransport, _ navigateur: NavigateurDeTest,
    connues: [Installation]? = nil
) async throws -> CompteEntre? {
    let service = ServiceAPI(transport: { _ in transport }, navigateur: navigateur)
    let garde = GardeHote(service: service, connues: { connues ?? [installation] })
    return try await garde.connecterParLeNavigateur(installation, origine: .saisie)
}

// MARK: - L'aller et l'échange

/// Le vecteur de l'annexe B de la RFC 7636 : le condensé est bien S256, sans bourrage.
@Test func leCondenseEstCeluiDePKCE() {
    #expect(
        DemandeDeConnexion.condense("dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk")
            == "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM")
}

@Test func leCodeSEchangeUneFoisContreLaSession() async throws {
    let serveur = ServeurParMethode([session: (.ok, compteServiALEntree)])
    let navigateur = NavigateurDeTest.honnete()
    #expect(try await entrer(residence, serveur, navigateur) == CompteEntre(email: "alix@example.com"))
    #expect(serveur.routes == [session])

    let page = try #require(navigateur.pages.first)
    #expect(navigateur.pages.count == 1)
    #expect(page.absoluteString.hasPrefix("\(origineOuverte)/auth/connexion-app#"))
    #expect(page.query() == nil, "la demande est dans le fragment, jamais dans la requête")
    let demande = champs(page)
    #expect(Set(demande.keys) == ["defi", "state"])
    #expect(demande.values.allSatisfy { $0.wholeMatch(of: /[A-Za-z0-9_-]{43}/) != nil }, "ce que la page exige")

    let corps = try #require(serveur.corps(de: session))
    let envoye = try #require(try JSONSerialization.jsonObject(with: corps) as? [String: String])
    #expect(Set(envoye.keys) == ["code", "code_verifier"])
    #expect(envoye["code"] == "code-inventé")
    let secret = try #require(envoye["code_verifier"])
    #expect(DemandeDeConnexion.condense(secret) == demande["defi"])
    #expect(!page.absoluteString.contains(secret), "le secret ne part qu'à l'échange")
}

@Test func deuxDemandesNePartagentRien() {
    let une = DemandeDeConnexion(residence.adresse), autre = DemandeDeConnexion(residence.adresse)
    #expect(une.verificateur != autre.verificateur)
    #expect(une.etat != autre.etat)
}

/// La forme exacte que la page rend, écrite à la main : l'émetteur encodé se lit à la lettre.
@Test func leRetourEncodeDeLaPageSeLit() throws {
    let demande = DemandeDeConnexion(residence.adresse)
    let fragment = "code=abc-_123&state=\(demande.etat)&iss=https%3A%2F%2Fresidence.example.com"
    let servi = try #require(URL(string: "https://coprofirst.fr/app/retour#\(fragment)"))
    #expect(try demande.code(dans: servi) == "abc-_123")
}

// MARK: - Un retour qui n'est pas celui de la demande : aucune requête

@Test(arguments: [
    "https://autre.example.com", "https://residence.example.com/", "http://residence.example.com",
    "https://RESIDENCE.example.com", "https://residence.example.com:8443", "",
])
func unAutreEmetteurNEnvoieRien(emetteur: String) async {
    let serveur = ServeurParMethode([session: (.ok, compteServiALEntree)])
    let navigateur = NavigateurDeTest { page in retour(etat: champs(page)["state"], emetteur: emetteur) }
    await #expect(throws: ErreurPasskey.retourRefuse) { try await entrer(residence, serveur, navigateur) }
    #expect(serveur.routes.isEmpty)
}

@Test func unRetourIncompletOuDUneAutreDemandeNEnvoieRien() async {
    let retours: [@Sendable (URL) -> URL] = [
        { _ in retour(etat: String(repeating: "a", count: 43), emetteur: origineOuverte) },
        { _ in retour(etat: nil, emetteur: origineOuverte) },
        { page in retour(etat: champs(page)["state"], emetteur: nil) },
        { page in retour(code: nil, etat: champs(page)["state"], emetteur: origineOuverte) },
        { page in retour(code: "", etat: champs(page)["state"], emetteur: origineOuverte) },
        { _ in URL(string: "https://coprofirst.fr/app/retour") ?? URL(filePath: "/") },
        // Un champ dit deux fois : aucun des deux ne se choisit.
        { page in
            let honnete = retour(etat: champs(page)["state"], emetteur: origineOuverte)
            return URL(string: honnete.absoluteString + "&code=autre") ?? honnete
        },
    ]
    for (rang, issue) in retours.enumerated() {
        let serveur = ServeurParMethode([session: (.ok, compteServiALEntree)])
        await #expect(throws: ErreurPasskey.retourRefuse, "retour n° \(rang)") {
            try await entrer(residence, serveur, NavigateurDeTest(issue))
        }
        #expect(serveur.routes.isEmpty, "retour n° \(rang)")
    }
}

@Test func uneDemandeTropVieilleNeVautPlusRien() throws {
    let depart = ContinuousClock.now
    let demande = DemandeDeConnexion(residence.adresse, maintenant: depart)
    let honnete = retour(etat: demande.etat, emetteur: origineOuverte)
    let avant = depart + .seconds(5 * 60 - 1)
    #expect(try demande.code(dans: honnete, maintenant: avant) == "code-inventé")
    #expect(throws: ErreurPasskey.expiree) {
        try demande.code(dans: honnete, maintenant: depart + .seconds(5 * 60))
    }
}

@Test func laPageFermeeNeDitRienEtNEnvoieRien() async {
    let serveur = ServeurParMethode([session: (.ok, compteServiALEntree)])
    let navigateur = NavigateurDeTest { _ in throw ErreurPasskey.annulee }
    await #expect(throws: ErreurPasskey.annulee) { try await entrer(residence, serveur, navigateur) }
    #expect(serveur.routes.isEmpty)
    #expect(ErreurPasskey.annulee.phrase == nil)
}

/// iOS range sous le même code la page fermée et l'association pas encore lue : la seconde
/// porte sa raison, et se dit.
@Test func laFermetureSeDistingueDUneAssociationManquante() {
    let code = ASWebAuthenticationSessionError.Code.canceledLogin.rawValue
    let domaine = ASWebAuthenticationSessionError.errorDomain
    let fermee = NSError(domain: domaine, code: code)
    let raison = [NSLocalizedFailureReasonErrorKey: "Application not associated with domain"]
    #expect(NavigateurSysteme.erreur(fermee) == .annulee)
    #expect(NavigateurSysteme.erreur(NSError(domain: domaine, code: code, userInfo: raison)) == .impossible)
    #expect(NavigateurSysteme.erreur(nil) == .impossible)
}

// MARK: - L'échange part une fois

@Test func laReponsePerdueNeSeRejouePas() async {
    let serveur = ServeurQuiCoupe()
    let navigateur = NavigateurDeTest.honnete()
    await #expect(throws: (any Error).self) { try await entrer(residence, serveur, navigateur) }
    #expect(serveur.envois == 1)
    #expect(navigateur.pages.count == 1)
}

/// Un 401 dit un code refusé, par la phrase du serveur : ni renouvellement, ni second envoi.
@Test func unCodeRefuseSeDitSansSeRejouer() async {
    let phrase = "Cette connexion a expiré. Recommencez depuis l’app."
    let serveur = ServeurParMethode([session: (.unauthorized, #"{"detail": "\#(phrase)"}"#)])
    await #expect(throws: ErreurService.refus(.init(phrase: phrase))) {
        try await entrer(residence, serveur, .honnete())
    }
    #expect(serveur.routes == [session])
}

// MARK: - Le secret

@Test func leSecretNeSeLitNiDansUnJournalNiDansUnDump() {
    let demande = DemandeDeConnexion(residence.adresse)
    var vidage = ""
    dump(demande, to: &vidage)
    for texte in [String(describing: demande), String(reflecting: demande), vidage] {
        #expect(!texte.contains(demande.verificateur.enClair))
    }
}

// MARK: - La garde et la voie

@Test func unHoteJamaisVuSeConfirmeAvantDOuvrirLaPage() async throws {
    let serveur = ServeurParMethode([:])
    let navigateur = NavigateurDeTest.honnete()
    #expect(try await entrer(residence, serveur, navigateur, connues: []) == nil)
    #expect(navigateur.pages.isEmpty)
    #expect(serveur.routes.isEmpty)
}

@Test func uneInstallationTropAncienneNOuvreRien() async {
    var ancienne = residence
    ancienne.versionContrat = VersionContrat.passkeys.description
    let serveur = ServeurParMethode([:])
    let navigateur = NavigateurDeTest.honnete()
    await #expect(throws: ErreurPasskey.impossible) { try await entrer(ancienne, serveur, navigateur) }
    #expect(navigateur.pages.isEmpty)
    #expect(serveur.routes.isEmpty)
}

@Test func laVoieSuitLInstallationEtLAppareil() throws {
    func voie(
        _ ios: OperatingSystemVersion = iOS(26), _ change: (inout Installation) -> Void = { _ in }
    ) -> VoiePasskey {
        var installation = residence
        change(&installation)
        return PasskeysDeLApp.voie(installation, ios: ios)
    }
    #expect(voie() == .navigateur)
    #expect(voie { $0.versionContrat = VersionContrat.passkeys.description } == .residenceAMettreAJour)
    #expect(voie { $0.versionContrat = VersionContrat.plancher.description } == .aucune)
    #expect(voie { $0.demonstration = true } == .aucune)
    #expect(voie { $0.demonstration = nil } == .aucune, "retenue avant #804, pas encore relue")
    #expect(voie(iOS(17, 3)) == .iosAMettreAJour)
    #expect(voie(iOS(17, 4)) == .aucune, "INCONNU, non offert")
    #expect(voie(iOS(18, 6)) == .aucune, "INCONNU, non offert")
    #expect(voie(iOS(27, 2)) == .navigateur)
    // Le domaine inscrit garde sa voie, sur tout iOS que l'app sert.
    #expect(voie(iOS(17)) { $0.adresse = URL(string: "https://5hostachy.fr") ?? $0.adresse } == .native)

    let principale = try #require(URL(string: "https://principale.example.com"))
    #expect(voie { $0.adresseDeclaree = "https://principale.example.com/" } == .adresseDeclaree(principale))
    #expect(voie { $0.adresseDeclaree = "\(origineOuverte)/" } == .navigateur, "la barre finale n'est pas un autre nom")
    #expect(voie { $0.adresseDeclaree = "http://secours.example.com" } == .navigateur, "la page du site dit son refus")
    #expect(voie { $0.adresseDeclaree = nil } == .navigateur)
    // Ce que le serveur dit quand son adresse n'est pas publique (`liens.DEFAUT_SITE`).
    #expect(voie { $0.adresseDeclaree = "https://localhost" } == .navigateur)
}

@Test func laConfigurationDitLAdresseDeclareeEtLaDemonstration() throws {
    let cles = ["site_nom": "Résidence d'essai", "site_url": origineOuverte, "mode_demo": "0"]
    let lue = try #require(Installation(adresse: residence.adresse, config: cles))
    #expect(lue.adresseDeclaree == origineOuverte)
    #expect(lue.demonstration == false)
    let demo = Installation(adresse: residence.adresse, config: cles.merging(["mode_demo": "1"]) { $1 })
    #expect(demo?.demonstration == true)
}
