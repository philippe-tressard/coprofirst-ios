// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Testing

@testable import CoproFirst

/// La vitrine lit `contenu.json` de coprofirst.fr (#51) : copie embarquée, cache, réseau.

/// Un `contenu.json` complet pour l'app, au format 1, avec ce que `modifier` y change.
private func contenu(_ modifier: (inout [String: Any]) -> Void = { _ in }) -> Data {
    let fonctions = ContenuVitrine.rangees.map { ["id": $0.id, "titre": "T-\($0.id)", "textes": ["L-\($0.id)"]] }
    let roles = ContenuVitrine.roles.map { ["id": $0.id, "titre": "R-\($0.id)", "textes": ["P-\($0.id)"]] }
    var json: [String: Any] = [
        "format": 1,
        "langue": "fr",
        "sections": [
            ["id": "heros", "titre": "Titre.", "textes": ["Première phrase. Deuxième phrase."]],
            ["id": "fonctions", "titre": "Section", "textes": ["Sous-titre"], "elements": fonctions],
            ["id": "demo", "titre": "Démo", "textes": ["Chapeau", "Avertissement", "Adresse"], "elements": roles],
        ],
    ]
    modifier(&json)
    return (try? JSONSerialization.data(withJSONObject: json)) ?? Data()
}

private func sansElement(_ id: String, dans section: String) -> (inout [String: Any]) -> Void {
    { json in
        let sections = (json["sections"] as? [[String: Any]]) ?? []
        json["sections"] = sections.map { bloc in
            guard bloc["id"] as? String == section else { return bloc }
            var copie = bloc
            copie["elements"] = ((bloc["elements"] as? [[String: Any]]) ?? []).filter { $0["id"] as? String != id }
            return copie
        }
    }
}

/// Une copie embarquée par langue de l'interface (#592), chacune complète et dans sa langue.
@Test(arguments: Langue.allCases)
func laCopieEmbarqueePorteChaqueIdDontLAppDepend(langue: Langue) throws {
    let contenu = try ContenuDuSite.lire(Data(ContenuEmbarque.json(langue).utf8))
    #expect(contenu.langue == langue.rawValue)
    for chemin in ContenuVitrine.idsRequis {
        let parties = chemin.split(separator: "/").map(String.init)
        let section = try #require(contenu.section(parties[0]), "section \(parties[0])")
        if parties.count == 2 { #expect(section.element(parties[1]) != nil, "élément \(chemin)") }
    }
    let pages = try #require(PagesVitrine.lire(Data(ContenuEmbarque.json(langue).utf8), langue: langue))
    #expect(pages.enSavoirPlus.rangees.map(\.id) == ContenuVitrine.rangees.map(\.id))
    #expect(pages.demo.personnages.map(\.code) == ["user-cs", "user-copro", "user-loc"])
    #expect(Vitrine.embarquee(langue) == pages)
}

/// Les deux copies ne disent pas la même chose : l'anglaise n'est pas la française recopiée.
@Test func laCopieAnglaiseEstEnAnglais() {
    #expect(Vitrine.embarquee(.en).enSavoirPlus.titre != Vitrine.embarquee(.fr).enSavoirPlus.titre)
    #expect(Vitrine.embarquee(.en).demo.titre == "Try it without installing anything")
}

/// Un contenu d'une autre langue, ou qui ne dit pas la sienne, ne donne pas de pages (#592).
@Test func unContenuDUneAutreLangueSeRefuse() {
    #expect(PagesVitrine.lire(contenu(), langue: .en) == nil, "du français pour la vitrine anglaise")
    #expect(PagesVitrine.lire(contenu { $0["langue"] = "en" }, langue: .en) != nil)
    #expect(PagesVitrine.lire(contenu { $0["langue"] = "en" }, langue: .fr) == nil)
    #expect(PagesVitrine.lire(contenu { $0["langue"] = nil }, langue: .fr) == nil, "sans langue dite")
}

/// Chaque langue a son adresse, son cache et sa page de la démo ; le français garde les siens.
@Test func chaqueLangueASesSources() {
    #expect(Vitrine.adresse(.fr)?.absoluteString == "https://coprofirst.fr/contenu.json")
    #expect(Vitrine.adresse(.en)?.absoluteString == "https://coprofirst.fr/en/contenu.json")
    #expect(Vitrine.nomDuCache(.fr) == "contenu-vitrine.json", "le cache déjà sur les appareils")
    #expect(Set(Langue.allCases.map(Vitrine.nomDuCache)).count == Langue.allCases.count)
    #expect(ContenuVitrine.pageIdentifiantsDemo(.fr)?.absoluteString == "https://coprofirst.fr/demo.html")
    #expect(ContenuVitrine.pageIdentifiantsDemo(.en)?.absoluteString == "https://coprofirst.fr/en/demo.html")
}

@Test func lesPagesSuiventLesIdsJamaisLesTitres() throws {
    let pages = try #require(PagesVitrine.lire(contenu(), langue: .fr))
    #expect(pages.enSavoirPlus.titre == "Titre.")
    #expect(pages.enSavoirPlus.chapeau == "Première phrase.")
    #expect(pages.enSavoirPlus.section == "Section")
    #expect(pages.enSavoirPlus.sousTitre == "Sous-titre")
    let badges = try #require(pages.enSavoirPlus.rangees.first { $0.id == "badges" })
    #expect(badges.titre == "T-badges" && badges.ligne == "L-badges" && badges.symbole == "key.fill")
    #expect(pages.demo.chapeau == "Chapeau" && pages.demo.avertissement == "Avertissement")
    #expect(pages.demo.personnages.first?.role == "R-conseil-syndical")
}

@Test func unChampInconnuSIgnoreUnFormatPlusRecentSeRefuse() throws {
    let enPlus = contenu { $0["nouveau"] = ["x": 1] }
    #expect(PagesVitrine.lire(enPlus, langue: .fr) != nil)
    #expect(throws: ContenuDuSite.Refus.formatInconnu(2)) {
        try ContenuDuSite.lire(contenu { $0["format"] = 2 })
    }
    #expect(PagesVitrine.lire(contenu { $0["format"] = 2 }, langue: .fr) == nil)
}

@Test func unIdRetireNeDonnePasDePagesAMoitieVides() {
    #expect(PagesVitrine.lire(contenu(sansElement("carnet", dans: "fonctions")), langue: .fr) == nil)
    #expect(PagesVitrine.lire(contenu(sansElement("locataire", dans: "demo")), langue: .fr) == nil)
    #expect(PagesVitrine.lire(Data("pas du JSON".utf8), langue: .fr) == nil)
}

@Test func laPremierePhraseNeCoupePasUneQuestionCitee() {
    #expect(premierePhrase("Un. Deux.") == "Un.")
    let citee = "« Où en est ma demande\u{00A0}? » Suite."
    #expect(premierePhrase(citee) == citee)
    #expect(premierePhrase("Sans point final") == "Sans point final")
    let chapeau = "Signalements suivis, voisins informés. Une application libre."
    #expect(premierePhrase(chapeau) == "Signalements suivis, voisins informés.")
}

/// Un lecteur qui rend toujours la même réponse, et compte ses appels.
private final class LecteurFactice: @unchecked Sendable {
    private let verrou = NSLock()
    private var nombre = 0
    let donnees: Data
    let statut: Int

    init(_ donnees: Data, statut: Int = 200) {
        self.donnees = donnees
        self.statut = statut
    }

    private var lues: [URL] = []

    var appels: Int { verrou.withLock { nombre } }
    var adresses: [URL] { verrou.withLock { lues } }

    func lire(_ requete: URLRequest) throws -> (Data, URLResponse) {
        verrou.withLock { nombre += 1 }
        if let url = requete.url { verrou.withLock { lues.append(url) } }
        let url = try #require(requete.url)
        let reponse = try #require(HTTPURLResponse(url: url, statusCode: statut, httpVersion: nil, headerFields: nil))
        return (donnees, reponse)
    }
}

private func fichierCache() -> URL {
    FileManager.default.temporaryDirectory.appendingPathComponent("vitrine-\(UUID().uuidString).json")
}

@MainActor
@Test func sansCacheLaCopieEmbarqueeSertPuisLeSiteLaRemplaceEtSeGarde() async throws {
    let cache = fichierCache()
    defer { try? FileManager.default.removeItem(at: cache) }
    let lecteur = LecteurFactice(contenu())
    let vitrine = Vitrine(lecteur: { try lecteur.lire($0) }, caches: [.fr: cache])
    #expect(vitrine.pages == Vitrine.embarquee(.fr))
    await vitrine.actualiser()
    #expect(vitrine.pages.enSavoirPlus.titre == "Titre.")
    await vitrine.actualiser()
    #expect(lecteur.appels == 1, "une lecture réussie par lancement")
    // Lancement suivant, hors ligne : la dernière lecture, gardée.
    let horsLigne = Vitrine(lecteur: nil, caches: [.fr: cache])
    #expect(horsLigne.pages.enSavoirPlus.titre == "Titre.")
}

@MainActor
@Test func uneReponseRefuseeOuIncompleteNeChangeRien() async {
    let cache = fichierCache()
    defer { try? FileManager.default.removeItem(at: cache) }
    let incomplet = contenu(sansElement("demande", dans: "fonctions"))
    for lecteur in [LecteurFactice(contenu(), statut: 404), LecteurFactice(incomplet)] {
        let vitrine = Vitrine(lecteur: { try lecteur.lire($0) }, caches: [.fr: cache])
        await vitrine.actualiser()
        #expect(vitrine.pages == Vitrine.embarquee(.fr))
        #expect(!FileManager.default.fileExists(atPath: cache.path))
    }
}

@MainActor
@Test func unCacheIllisibleLaisseLaCopieEmbarquee() throws {
    let cache = fichierCache()
    defer { try? FileManager.default.removeItem(at: cache) }
    try Data(#"{"format":1,"sections":[]}"#.utf8).write(to: cache)
    #expect(Vitrine(lecteur: nil, caches: [.fr: cache]).pages == Vitrine.embarquee(.fr))
}

/// La vitrine anglaise ne se remplit jamais de français (#592) : ni par le cache de l'autre
/// langue, ni par un contenu français servi, ni hors ligne.
@MainActor
@Test func laVitrineAnglaiseNeSeRemplitJamaisDeFrancais() async throws {
    let (francais, anglais) = (fichierCache(), fichierCache())
    defer { for f in [francais, anglais] { try? FileManager.default.removeItem(at: f) } }
    try contenu().write(to: francais)
    let servi = LecteurFactice(contenu())
    let vitrine = Vitrine(lecteur: { try servi.lire($0) }, caches: [.fr: francais, .en: anglais])
    #expect(vitrine.pages(.fr).enSavoirPlus.titre == "Titre.", "le cache français, en français")
    #expect(vitrine.pages(.en) == Vitrine.embarquee(.en), "pas le cache français")
    await vitrine.actualiser(.en)
    #expect(servi.adresses.map(\.absoluteString) == ["https://coprofirst.fr/en/contenu.json"])
    #expect(vitrine.pages(.en) == Vitrine.embarquee(.en), "un contenu français servi est refusé")
    #expect(!FileManager.default.fileExists(atPath: anglais.path), "ni gardé")
    #expect(Vitrine(lecteur: nil, caches: [.en: francais]).pages(.en) == Vitrine.embarquee(.en), "hors ligne")
}

/// Un contenu anglais servi remplit la vitrine anglaise et son cache, sans toucher au français.
@MainActor
@Test func unContenuAnglaisServiSeLitEtSeGardeDansSaLangue() async throws {
    let (francais, anglais) = (fichierCache(), fichierCache())
    defer { for f in [francais, anglais] { try? FileManager.default.removeItem(at: f) } }
    let servi = LecteurFactice(contenu { $0["langue"] = "en" })
    let vitrine = Vitrine(lecteur: { try servi.lire($0) }, caches: [.fr: francais, .en: anglais])
    await vitrine.actualiser(.en)
    #expect(vitrine.pages(.en).enSavoirPlus.titre == "Titre.")
    #expect(vitrine.pages(.fr) == Vitrine.embarquee(.fr))
    #expect(!FileManager.default.fileExists(atPath: francais.path))
    #expect(Vitrine(lecteur: nil, caches: [.en: anglais]).pages(.en).enSavoirPlus.titre == "Titre.")
}

/// L'aperçu du fil d'« En savoir plus » suit la langue de l'interface (#592) : en anglais, les
/// textes inventés et ce que le serveur servirait (« D-2 », « Today », « Co-owners ») ; en
/// français, les trois premières cartes du fil inventé, une seule écriture.
@Test func lApercuDuFilSuitLaLangueDeLaVitrine() throws {
    let horloge = Apercu.Horloge(maintenant: .now, calendrier: Chronologie.calendrier)
    let anglais = Apercu.filDeLaVitrine(.en, horloge: horloge)
    #expect(anglais.map(\.id) == ["ticket_ouvert:41", "publication:12", "ticket_mis_a_jour:44"])
    #expect(anglais.map(\.titre) == [
        "Water leak from the car park ceiling", "Water cut-off on Thursday from 9 am to 12 noon",
        "Chimney flue sweeping",
    ])
    #expect(anglais.map { $0.echeance?.libelle } == [nil, "D-2", "Today"])
    #expect(anglais[2].lecture?.court == "Co-owners")
    let francais = Apercu.filDeLaVitrine(.fr, horloge: horloge)
    #expect(francais.map(\.titre) == Apercu.filInvente(horloge).prefix(3).map(\.titre))
    #expect(francais.map { $0.echeance?.libelle } == [nil, "J-2", "Jour J"])
    #expect(francais[2].lecture?.court == "Copropriétaires")
}
