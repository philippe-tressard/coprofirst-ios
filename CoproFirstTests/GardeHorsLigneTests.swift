// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI
import Testing
import UIKit

@testable import CoproFirst

// Ce que l'Espace CS et l'administration n'ont pas à laisser sur l'appareil (#952) : une photo
// ouverte de là ne se garde pas hors ligne ; la même, ouverte depuis un dossier, si — dans les
// deux ordres, les copies en mémoire et sur le disque comprises.

/// Le serveur de la résidence, à la place du réseau : ses fichiers, et le dossier 41.
private final class ServeurDeFichiers: URLProtocol {
    static let jpeg = PhotoDessinee.jpeg("/uploads/garde.jpg")
    private static let dossier: Data? = {
        let lus = try? JSONSerialization.jsonObject(with: Data(FixturesDetailAffaire.affaires.utf8)) as? [[String: Any]]
        return lus?.first { $0["id"] as? Int == 41 }.flatMap { try? JSONSerialization.data(withJSONObject: $0) }
    }()

    private static func corps(_ chemin: String) -> (type: String, octets: Data)? {
        // Par la fin : le client joint la base « /api/ » et la route « /tickets/… ».
        if chemin.hasPrefix("/uploads/") { return ("image/jpeg", jpeg) }
        if chemin.hasSuffix("/tickets/41") { return dossier.map { ("application/json", $0) } }
        let listes = ["/tickets/41/evolutions", "/tickets/41/messages"]
        return listes.contains(where: chemin.hasSuffix) ? ("application/json", Data("[]".utf8)) : nil
    }

    override static func canInit(with request: URLRequest) -> Bool { true }
    override static func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}
    override func startLoading() {
        let servi = request.url.flatMap { Self.corps($0.path()) }
        guard let adresse = request.url,
            let reponse = HTTPURLResponse(
                url: adresse, statusCode: servi == nil ? 404 : 200, httpVersion: nil,
                headerFields: ["Content-Type": servi?.type ?? "text/plain"])
        else { return }
        client?.urlProtocol(self, didReceive: reponse, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: servi?.octets ?? Data())
        client?.urlProtocolDidFinishLoading(self)
    }
}

/// Le service réel sur ce serveur, avec un magasin jetable et une résidence à lui : les
/// mémoires de l'app sont communes à tous les tests.
private struct Banc {
    let disque = MagasinDeTest()
    let magasin: LecturesGardees
    let service: ServiceAPI
    let residence: Installation

    init() throws {
        magasin = disque.magasin()
        service = ServiceAPI(sessions: SessionsParHote(protocoles: [ServeurDeFichiers.self]), lectures: magasin)
        residence = Installation(
            adresse: try #require(URL(string: "https://\(UUID().uuidString.lowercased()).test")), nom: "Résidence",
            aUnLogo: false)
    }

    func gardee(_ chemin: String) -> Bool {
        magasin.lire(LectureGardee.cleFichier(chemin), de: residence.hote) != nil
    }
}

private func page(_ id: String) throws -> PageDeNavigation {
    try #require(PagesParDefaut.toutes.first { $0.id == id })
}

@Suite("Garde hors ligne — selon la page d'où l'on ouvre (#952)", .serialized)
struct GardeHorsLigneTests {
    private let chemin = "/uploads/lots/garde.jpg"

    @Test func chaquePageDitCeQuElleGarde() {
        let gardees = PagesParDefaut.toutes.filter(GardeHorsLigne.garde).map(\.id)
        #expect(
            Set(gardees) == [
                "tableau-de-bord", "residence", "mes-demandes", "mon-lot", "annuaire", "communaute", "faq",
            ], "ni l'Espace CS, ni l'administration, ni ce que le conseil est seul à voir")
    }

    @Test func uneLectureQuiNeGardeRienNEcritRienEtNEffaceRien() async throws {
        let banc = try Banc()
        defer { banc.disque.nettoyer() }
        _ = try await banc.service.fichierConsultable(chemin, dans: banc.residence, garder: false)
        #expect(!banc.gardee(chemin))
        #expect(banc.disque.tousLesFichiers.isEmpty)
        _ = try await banc.service.fichierConsultable(chemin, dans: banc.residence, garder: true)
        #expect(banc.gardee(chemin), "depuis un dossier, elle se garde")
        _ = try await banc.service.fichierConsultable(chemin, dans: banc.residence, garder: false)
        #expect(banc.gardee(chemin), "la rouvrir depuis l'Espace CS ne la retire pas au dossier")
    }

    /// Un PDF déposé à la place d'une photo suit la même règle : tout `/uploads/`, pas les images.
    @Test(arguments: [[false, true], [true, false]], ["/uploads/lots/garde.jpg", "/uploads/lots/plan.pdf"])
    func unePieceOuverteEnGrandSeGardeSelonLaPage(_ ordre: [Bool], _ chemin: String) async throws {
        let banc = try Banc()
        defer { banc.disque.nettoyer() }
        for garder in ordre {
            let lues = try await PiecesLocales.partagees.fichiers(
                [chemin], dans: banc.residence, garder: garder, service: banc.service)
            #expect(try Data(contentsOf: lues[0]) == ServeurDeFichiers.jpeg)
            #expect(banc.gardee(chemin) == (garder || ordre[0]))
        }
    }

    @Test func laCopieDUnePieceNonGardeePartAuLancementSuivant() async throws {
        let banc = try Banc()
        defer { banc.disque.nettoyer() }
        func ouvrir(garder: Bool) async throws -> URL {
            try await PiecesLocales.partagees.fichiers(
                [chemin], dans: banc.residence, garder: garder, service: banc.service)[0]
        }
        let (dossier, conseil) = (try await ouvrir(garder: true), try await ouvrir(garder: false))
        banc.service.purgerLesLectures(sauf: [banc.residence])
        #expect(!FileManager.default.fileExists(atPath: conseil.path()))
        #expect(FileManager.default.fileExists(atPath: dossier.path()), "celle du dossier reste")
        #expect(FileManager.default.fileExists(atPath: try await ouvrir(garder: false).path()), "elle se rouvre")
        Fichiers.effacer(.consultees)
    }

    @Test(arguments: [["espace-cs", "mes-demandes"], ["mes-demandes", "espace-cs"]])
    @MainActor func unePhotoAfficheeSeGardeSelonLaPage(_ ordre: [String]) async throws {
        let banc = try Banc()
        defer { banc.disque.nettoyer() }
        for id in ordre {
            let ecran = AnyView(
                PhotoProtegee(chemin: chemin, installation: banc.residence).frame(width: 90, height: 90))
            try await montrer(ecran, page: try page(id), banc) {
                ImagesGardees.photos.image(ou: { $0.hote == banc.residence.hote && $0.garder == (id != "espace-cs") })
                    != nil
            }
            #expect(banc.gardee(chemin) == (id != "espace-cs" || ordre[0] != "espace-cs"), "\(id)")
        }
    }

    /// Le dossier se garde d'où qu'il soit ouvert : son texte l'est par sa route, ses photos avec lui.
    @Test(arguments: [UserInterfaceSizeClass.compact, .regular])
    @MainActor func unDossierOuvertDepuisLesCourrielsSeRelitAvecSaPhoto(
        _ classe: UserInterfaceSizeClass
    ) async throws {
        let banc = try Banc()
        defer { banc.disque.nettoyer() }
        let photo = "/uploads/tickets/41-1.jpg"
        let courriels = AnyView(
            ListeEtFiche(selection: .constant(Optional(AffaireAOuvrir(id: 41)))) {
                Text(verbatim: "Courriels")
            } fiche: {
                DetailAffaireView(id: $0.id, installation: banc.residence)
            })
        try await montrer(courriels, page: try page("espace-cs"), banc, classe: classe) { banc.gardee(photo) }

        _ = banc.service.consulterHorsLigne(banc.residence)
        #expect(banc.magasin.enConsultation(banc.residence.hote), "plus rien ne part vers la résidence")
        let relu = try await banc.service.affaire(41, dans: banc.residence)
        #expect(relu.pieces.photos.first == photo)
        let lue = try await banc.service.fichierConsultable(photo, dans: banc.residence, garder: true)
        #expect(lue == ServeurDeFichiers.jpeg)
    }

    /// Ce que lit une vue de la page : à sa place, en feuille, ou dans une fiche.
    @MainActor private final class Lus { var valeurs: [String: Bool] = [:] }

    private struct Temoin: View {
        let nom: String
        let lus: Lus
        @Environment(\.gardeHorsLigne) private var garder

        var body: some View { Color.clear.onAppear { lus.valeurs[nom] = garder } }
    }

    @Test(arguments: [UserInterfaceSizeClass.compact, .regular], ["espace-cs", "mes-demandes"])
    @MainActor func laFicheEtLaFeuilleSuiventLaPage(_ classe: UserInterfaceSizeClass, _ id: String) async throws {
        let (banc, lus) = (try Banc(), Lus())
        defer { banc.disque.nettoyer() }
        let ecran = AnyView(
            ListeEtFiche(selection: .constant(Optional(1))) {
                Temoin(nom: "liste", lus: lus)
            } fiche: { _ in
                Temoin(nom: "fiche", lus: lus)
                    .sheet(isPresented: .constant(true)) { Temoin(nom: "feuille", lus: lus) }
            })
        try await montrer(ecran, page: try page(id), banc, classe: classe) {
            lus.valeurs["fiche"] != nil && lus.valeurs["feuille"] != nil
        }
        let attendu = id != "espace-cs"
        #expect(lus.valeurs["fiche"] == attendu)
        #expect(lus.valeurs["feuille"] == attendu)
        #expect(lus.valeurs["liste"] ?? attendu == attendu)
    }

    /// L'écran, tel que le registre des menus le présente, dans la page et sa colonne de fiche.
    @MainActor private func montrer(
        _ ecran: AnyView, page: PageDeNavigation, _ banc: Banc, classe: UserInterfaceSizeClass = .compact,
        jusqua pret: () -> Bool
    ) async throws {
        let reglages = try #require(UserDefaults(suiteName: "tests.\(UUID().uuidString)"))
        let parcours = Parcours(
            service: banc.service, connues: InstallationsConnues(reglages: reglages, coffre: CoffreEnMemoire()))
        let contexte = ContexteDeMenu(
            page: page, installation: banc.residence, chemin: .constant(NavigationPath()))
        let vue = PageEtColonneDeFiche(barreCommune: true) {
            NavigationStack { RegistreDesMenus.habiller(ecran, contexte) }
        }
        .environment(\.horizontalSizeClass, classe)
        .environment(parcours)
        .environment(Reseau(fige: true))
        let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let fenetre = UIWindow(windowScene: scene)
        fenetre.rootViewController = UIHostingController(rootView: vue)
        fenetre.makeKeyAndVisible()
        defer {
            fenetre.rootViewController?.dismiss(animated: false)
            fenetre.isHidden = true
        }
        for _ in 0..<250 where !pret() { try await Task.sleep(for: .milliseconds(20)) }
        #expect(pret(), "l'écran s'est affiché")
    }
}
