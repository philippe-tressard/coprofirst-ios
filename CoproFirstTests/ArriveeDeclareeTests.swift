// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Testing

@testable import CoproFirst

// L'arrivée ou l'achat déclaré (coprofirst#4130, #837) — les cas d'`arrivee-declaree.spec.ts` du site : rien n'est
// obligatoire, une question ne paraît que si la réponse d'avant la rend utile, et ce qu'une réponse masque ne part pas.

private func residence(contratLu: Bool = true) -> Installation {
    Installation(
        adresse: URL(string: "https://arrivee.test")!, nom: "Résidence", aUnLogo: false,
        versionContrat: contratLu ? VersionContrat.plancher.description : nil)
}

private let resident = QuestionsDArrivee(statut: StatutDuCompte.coproprietaireResident)
private let bailleur = QuestionsDArrivee(statut: StatutDuCompte.coproprietaireBailleur)
private let locataire = QuestionsDArrivee(statut: StatutDuCompte.locataire)

private func objet(_ octets: Data?) throws -> [String: Any] {
    let lus = try #require(octets)
    return try #require(try JSONSerialization.jsonObject(with: lus) as? [String: Any])
}

@Suite struct ReglesArriveeTests {
    @Test func chaqueProfilASesQuestions() {
        #expect(resident.emmenage && resident.achat && !resident.locataire)
        #expect(!bailleur.emmenage && bailleur.achat, "un bailleur achète sans emménager")
        #expect(locataire.emmenage && !locataire.achat && locataire.locataire)
        for statut in ["syndic", "mandataire", "aidant", "admin_technique", "inconnu"] {
            #expect(QuestionsDArrivee(statut: statut).aucune, "\(statut) : aucune question")
        }
    }

    @Test func unAcheteurEnvoieCeQuIlADitEtRienDeCeQuiEstMasque() {
        var saisie = SaisieArrivee()
        saisie.emmenage = true
        saisie.interphone = "Nouvelle-Durand"
        saisie.achat = true
        saisie.dateConnue = true
        saisie.date = FormatsDuSite.lire("2026-12-01") ?? .distantPast
        saisie.biens = [.logement: .init(coche: true, numero: "214"), .parking: .init(coche: true, numero: " 12, 13 ,")]
        saisie.aPlusieurs = true
        saisie.enSociete = true
        saisie.societe = " SCI EXEMPLE "
        // La personne se reprend : elle n'a pas emménagé. Le nom pour l'interphone ne part plus.
        saisie.emmenage = false
        #expect(
            saisie.envoyee(resident, avecSociete: true)
                == .init(
                    emmenage: false, achat: true, date: "2026-12-01", ancien: nil, aPlusieurs: true, interphone: nil,
                    biens: [
                        .init(nature: .logement, numero: "214"), .init(nature: .parking, numero: "12"),
                        .init(nature: .parking, numero: "13"),
                    ], societe: "SCI EXEMPLE"))
        #expect(saisie.envoyee(resident, avecSociete: false).societe == nil, "au profil, la société ne part pas")
        saisie.achat = false
        let sansAchat = saisie.envoyee(resident, avecSociete: true)
        #expect(sansAchat.date == nil && sansAchat.biens.isEmpty && sansAchat.aPlusieurs == nil)
        #expect(sansAchat.societe == "SCI EXEMPLE", "le bien peut être à une société sans achat récent")
    }

    @Test func unLocataireDitLeDebutDeSonBailEtRienDUnAchat() {
        var saisie = SaisieArrivee()
        saisie.emmenage = true
        saisie.achat = true
        saisie.ancien = "Morgan FICTIF"
        saisie.enSociete = true
        saisie.dateConnue = true
        saisie.date = FormatsDuSite.lire("2026-12-15") ?? .distantPast
        #expect(
            saisie.envoyee(locataire, avecSociete: true) == .init(emmenage: true, date: "2026-12-15"),
            "ni achat, ni ancien copropriétaire, ni société")
        #expect(locataire.libelleDate == TextesArrivee.debutBail && resident.libelleDate == TextesArrivee.dateAchat)
    }

    @Test func rienDeReponduNEnvoieRien() {
        #expect(SaisieArrivee().envoyee(resident, avecSociete: true) == .init())
        #expect(!SaisieArrivee().concerneUnBien(resident) && !SaisieArrivee().concerneUnBien(locataire))
    }

    @Test func laSocieteAbsenteEffaceeOuNommeeSontTroisReponses() {
        var saisie = SaisieArrivee()
        saisie.societe = "SCI EXEMPLE"
        #expect(saisie.envoyee(bailleur, avecSociete: true).societe == nil, "sans réponse : inchangée")
        saisie.enSociete = false
        #expect(saisie.envoyee(bailleur, avecSociete: true).societe == "", "« non » : effacée")
    }

    @Test func auPlusLaBorneDuContrat() {
        var saisie = SaisieArrivee()
        saisie.achat = true
        saisie.biens[.cave] = .init(coche: true, numero: (1...30).map(String.init).joined(separator: ","))
        #expect(saisie.envoyee(bailleur, avecSociete: false).biens.count == LimitesArrivee.biens)
    }

    /// La borne est celle d'UN numéro : la liste relue, plus longue, tient entière dans le champ.
    @Test func laBorneDUnNumeroNeCoupePasLaListe() {
        var lue = ArriveeDeclaree(achat: true)
        let numeros = (101...110).map(String.init)
        lue.biens = numeros.enumerated().map { .init(id: $0.offset, nature: "parking", numero: $0.element) }
        var saisie = SaisieArrivee(lue)
        let liste = saisie.biens[.parking]?.numero ?? ""
        #expect(liste.count > LimitesArrivee.numero)
        #expect(liste.borne(a: SaisieArrivee.Bien.caracteres) == liste)
        #expect(saisie.envoyee(bailleur, avecSociete: false).biens.map(\.numero) == numeros)
        saisie.biens = [.cave: .init(coche: true, numero: String(repeating: "9", count: 30))]
        let envoye = saisie.envoyee(bailleur, avecSociete: false).biens.first?.numero
        #expect(envoye?.count == LimitesArrivee.numero)
    }

    @Test func laSaisieReprendLesReponses() throws {
        let lue = try #require(try FixturesArrivee.parCompte()[501])
        let saisie = SaisieArrivee(lue)
        #expect(saisie.biens[.logement] == .init(coche: true, numero: "21"))
        #expect(saisie.biens[.cave] == .init(coche: true, numero: ""))
        #expect(saisie.biens[.parking] == nil && saisie.enSociete == true && saisie.dateConnue)
        let renvoyee = saisie.envoyee(resident, avecSociete: true)
        #expect(renvoyee.date == lue.date && renvoyee.ancien == lue.ancien && renvoyee.societe == lue.societe)
        #expect(renvoyee.biens == [.init(nature: .logement, numero: "21"), .init(nature: .cave, numero: nil)])
    }
}

@Suite struct ReponsesRelueArriveeTests {
    private func libelles(_ lignes: [LigneDArrivee]) -> [String] { lignes.map(\.libelle) }

    @Test func leConseilLitAussiCeQuiNEstPasPrecise() throws {
        let lue = try #require(try FixturesArrivee.parCompte()[11])
        let lignes = lue.lignes(resident, pourLeConseil: true)
        #expect(
            libelles(lignes) == [
                TextesArrivee.emmenagementRecent, TextesArrivee.achatRecent, TextesArrivee.dateAchat,
                TextesArrivee.ancien, TextesArrivee.achatAPlusieurs, TextesArrivee.biens,
                TextesArrivee.societeProprietaire,
            ])
        #expect(lignes[3].valeur == TextesArrivee.nonPrecise)
        #expect(lignes[5].valeur == "Cave 16, Parking")
        let auProfil = lue.lignes(resident, pourLeConseil: false)
        #expect(!libelles(auProfil).contains(TextesArrivee.ancien), "sans valeur, la personne ne lit pas de ligne")
        #expect(!libelles(auProfil).contains(TextesArrivee.societeProprietaire))
    }

    @Test func uneDeclarationTraiteeNeDitPlusLesBiens() throws {
        var lue = try #require(try FixturesArrivee.parCompte()[12])
        #expect(lue.biensARegler.map(\.nom) == ["Logement 31"])
        lue.traitee = true
        #expect(lue.biensARegler.isEmpty && !lue.aReglerSansBien)
        #expect(
            libelles(lue.lignes(locataire, pourLeConseil: true))
                == [TextesArrivee.emmenagementRecent, TextesArrivee.nomInterphone])
    }

    @Test func lAncienInutileNeSeDitPas() throws {
        var lue = try #require(try FixturesArrivee.parCompte()[501])
        lue.ancienInutile = true
        #expect(!libelles(lue.lignes(resident, pourLeConseil: true)).contains(TextesArrivee.ancien))
    }

    @Test func uneNatureInconnueResteLisible() {
        #expect(BienDeclare(id: 1, nature: "grenier", numero: "3").nom == "\(ReplisServis.type) 3")
    }

    @Test func sansBienLaDeclarationEntiereSeTraite() {
        var lue = ArriveeDeclaree(renseignee: true, emmenage: true)
        #expect(lue.aReglerSansBien)
        lue.emmenage = false
        #expect(!lue.aReglerSansBien, "deux « non » n'ont rien à régler")
    }

    @Test func laReponseRegleLaCaseNouvelArrivant() {
        let oui = ArriveeDeclaree(renseignee: true, emmenage: true)
        let non = ArriveeDeclaree(renseignee: true, emmenage: false)
        var arrivant = CaseNouvelArrivant()
        arrivant.suivre(oui, apres: nil)
        #expect(arrivant.cochee, "« J'emménage » coche la case")
        arrivant.suivre(non, apres: oui)
        #expect(!arrivant.cochee, "complétée en « non », la réponse la décoche")

        arrivant.suivre(oui, apres: non)
        arrivant.cochee = false
        arrivant.suivre(ArriveeDeclaree(renseignee: true, emmenage: true, achat: true), apres: oui)
        #expect(!arrivant.cochee, "la même réponse relue ne recoche pas la case décochée")
    }

    /// Le conseil n'attend pas la fin de la lecture : la réponse lue après coup ne défait pas son choix.
    @Test func laPremiereLectureNeDefaitPasLeChoixDuConseil() {
        for (choix, reponse) in [(true, false), (false, true)] {
            var arrivant = CaseNouvelArrivant()
            arrivant.cochee = true
            arrivant.cochee = choix
            arrivant.suivre(ArriveeDeclaree(renseignee: true, emmenage: reponse), apres: nil)
            #expect(arrivant.cochee == choix, "choisi \(choix), répondu \(reponse)")
        }
    }
}

@Suite struct ServiceArriveeTests {
    private let service = ServiceSimule(delai: .zero)

    @Test func sansContratLuPasDeService() {
        let _: any ServiceArrivee = ServiceAPI()
        #expect(residence(contratLu: false).arrivees(par: service) == nil)
        #expect(residence().arrivees(par: service) != nil)
    }

    @Test func repondreEnvoieLeCorpsDuContrat() async throws {
        let route = "PUT /auth/mon-arrivee"
        let serveur = ServeurParMethode([route: (.ok, FixturesArrivee.laMienne)])
        let api = ServiceAPI(transport: { _ in serveur })
        _ = try await api.repondre(
            .init(achat: true, date: "2026-12-01", biens: [.init(nature: .cave, numero: "12")]), dans: residence())
        let corps = try objet(serveur.corps(de: route))
        #expect(corps["achat"] as? Bool == true && corps["date_arrivee"] as? String == "2026-12-01")
        #expect(corps["biens"] as? [[String: String]] == [["nature": "cave", "numero": "12"]])
        #expect(corps["societe"] == nil, "absente : le serveur la laisse inchangée")
    }

    @Test func completerRenvoieLaVersionEtLaPhraseDUnRefus() async throws {
        let route = "PUT /admin/utilisateurs/501/arrivee"
        let phrase = "Cette personne a changé ses réponses : rechargez la page"
        let serveur = ServeurParMethode([route: (.conflict, #"{"detail": "\#(phrase)"}"#)])
        await #expect(throws: ErreurService.refus(.init(phrase: phrase))) {
            _ = try await ServiceAPI(transport: { _ in serveur }).completer(
                .init(societe: ""), version: "abc", duCompte: 501, dans: residence())
        }
        let corps = try objet(serveur.corps(de: route))
        #expect(corps["version"] as? String == "abc" && corps["societe"] as? String == "", "vide : effacée")
    }

    @Test func traiterEtRattacherSuiventLeurRoute() async throws {
        let racine = "/admin/utilisateurs/11"
        let serveur = ServeurParMethode([
            "POST \(racine)/arrivee/traiter": (.ok, FixturesArrivee.achat),
            "POST \(racine)/societe/confirmer": (.ok, FixturesArrivee.achat),
        ])
        let api = ServiceAPI(transport: { _ in serveur })
        _ = try await api.traiter(bien: 3, duCompte: 11, dans: residence())
        _ = try await api.confirmer(lotsDeSociete: [73], duCompte: 11, dans: residence())
        #expect(try objet(serveur.corps(de: "POST \(racine)/arrivee/traiter"))["bien_id"] as? Int == 3)
        #expect(try objet(serveur.corps(de: "POST \(racine)/societe/confirmer"))["import_ids"] as? [Int] == [73])
    }

    /// Vidée au profil, la société l'est aussi au serveur — là où elle sert à retrouver des lots.
    @Test func laSocieteVideePartVide() async throws {
        let route = "PATCH /auth/me"
        let saisie = SaisieIdentite(prenom: "Camille", nom: "EXEMPLE", email: "camille@example.com", societe: " ")
        for (contratLu, attendue) in [(true, "" as String?), (false, nil)] {
            let serveur = ServeurParMethode([route: (.noContent, "")])
            _ = try? await ServiceAPI(transport: { _ in serveur })
                .modifierIdentite(saisie, ancienne: "camille@example.com", dans: residence(contratLu: contratLu))
            #expect(try objet(serveur.corps(de: route))["societe"] as? String == attendue)
        }
    }
}

@MainActor
@Suite struct ArriveeDuCompteTests {
    private let service = ServiceSimule(delai: .zero)

    private func arrivee(_ compte: Int, _ statut: String) throws -> ArriveeDuCompte {
        try #require(ArriveeDuCompte(compte: compte, statut: statut, service: service, installation: residence()))
    }

    @Test func niContratInconnuNiProfilSansQuestion() {
        let resident = StatutDuCompte.coproprietaireResident
        let inconnu = residence(contratLu: false)
        #expect(ArriveeDuCompte(compte: 501, statut: resident, service: service, installation: inconnu) == nil)
        #expect(ArriveeDuCompte(compte: 503, statut: "aidant", service: service, installation: residence()) == nil)
    }

    @Test func uneLectureRateeSeDitSansBloquer() async throws {
        let api = ServiceAPI(transport: { _ in ServeurParMethode([:]) })
        let lue = try #require(
            ArriveeDuCompte(
                compte: 501, statut: StatutDuCompte.locataire, service: api, installation: residence()))
        await lue.lire()
        #expect(lue.lue == nil && lue.erreur == TextesArrivee.illisibles)
    }

    @Test func aucunLotDeSocieteNEstCocheDAvance() async throws {
        let lue = try arrivee(501, StatutDuCompte.coproprietaireResident)
        await lue.lire()
        #expect(lue.lue?.lotsDeSociete.count == 2 && lue.retenus.isEmpty)
        lue.retenus = [71]
        try await lue.rattacher()
        #expect(lue.lue?.lotsDeSociete.map(\.id) == [72] && lue.retenus.isEmpty)
    }

    /// Un autre membre du conseil a rattaché le 71 entre-temps : le refus relit la liste (#873).
    @Test func unRefusRelitLesLotsDeSociete() async throws {
        let lue = try arrivee(501, StatutDuCompte.coproprietaireResident)
        await lue.lire()
        lue.retenus = [71, 72]
        _ = try await service.confirmer(lotsDeSociete: [71], duCompte: 501, dans: residence())
        await #expect(throws: ErreurService.self) { try await lue.rattacher() }
        #expect(lue.lue?.lotsDeSociete.map(\.id) == [72] && lue.retenus == [72] && !lue.enCours)
    }

    @Test func noterTraiteNeDecochePasLesLotsDeSociete() async throws {
        let lue = try arrivee(11, StatutDuCompte.coproprietaireResident)
        await lue.lire()
        lue.retenus = [73]
        try await lue.traiter(3)
        #expect(lue.lue?.biensARegler.map(\.id) == [4] && lue.retenus == [73])
        try await lue.traiter(4)
        #expect(lue.lue?.traitee == true && lue.enCours == false)
    }

    @Test func completerSurDesReponsesChangeesRelitLesNouvelles() async throws {
        let (l, r) = (try arrivee(11, StatutDuCompte.coproprietaireResident), residence())
        await l.lire()
        let ouverte = try #require(l.lue?.version)
        _ = try await service.completer(.init(emmenage: true), version: ouverte, duCompte: 11, dans: r)
        await #expect(throws: ErreurService.self) { try await l.completer(.init(), version: ouverte) }
        #expect(l.lue?.emmenage == true && l.lue?.version != ouverte, "la feuille rouverte part des nouvelles")
    }

    @Test func laSocieteChangeeRetireLesCasesQuiNeSeVoientPlus() async throws {
        let lue = try arrivee(501, StatutDuCompte.coproprietaireResident)
        await lue.lire()
        lue.retenus = [71, 72]
        let version = try #require(lue.lue?.version)
        try await lue.completer(.init(achat: true, societe: ""), version: version)
        #expect(lue.retenus.isEmpty)
    }

    @Test func laValidationDitLesLotsDeSocieteRattaches() async throws {
        let etat = EtatComptesCS()
        await etat.charger(service, ServiceSimule.residence)
        let compte = try #require(etat.comptes.first)
        let annonce = try await etat.valider(
            compte, accueil: nil, rattacher: {}, service, ServiceSimule.residence)
        #expect(annonce?.texte.hasSuffix(TextesArrivee.rattaches) == true)
    }

    /// Le compte se valide d'abord ; un lot qui ne se rattache pas ne défait rien, il se dit.
    @Test func laValidationSeFaitMemeSansLesLotsDeSociete() async throws {
        let etat = EtatComptesCS()
        await etat.charger(service, ServiceSimule.residence)
        let compte = try #require(etat.comptes.first)
        let annonce = try await etat.valider(
            compte, accueil: nil,
            rattacher: { throw ErreurService.refus(.init(phrase: "Ces lots ne sont plus proposés")) },
            service, ServiceSimule.residence)
        #expect(annonce?.ton == .warning && !etat.comptes.contains(compte))
        #expect(annonce?.texte.hasSuffix(TextesArrivee.nonRattaches("Ces lots ne sont plus proposés")) == true)
    }
}

@Suite struct BailPrepareTests {
    @Test func leBailPrepareReprendLeCompteLeLotEtLaDate() throws {
        let bail = BailAPreparer(
            locataire: .init(id: 12, nom: "Dominique FICTIF"), lot: 31, entree: "2026-12-15")
        let envoye = SaisieArrivant(prepare: bail).envoye
        #expect(envoye.lotIds == [31] && envoye.compte == 12 && envoye.entree == "2026-12-15" && envoye.nom == nil)
        #expect(!SaisieArrivant(prepare: bail).incomplete, "le compte fait foi : aucun nom à saisir")
        let vide = SaisieArrivant(prepare: nil)
        let vierge = SaisieArrivant(entreeConnue: false).envoye
        #expect(vide.envoye == vierge && !vide.entreeConnue, "sans fiche, rien n'est repris")
        #expect(vide.incomplete)
    }

    @Test func sansLotNiDateLeConseilChoisit() {
        let saisie = SaisieArrivant(prepare: .init(locataire: .init(id: 12, nom: "Dominique FICTIF")))
        #expect(saisie.incomplete && saisie.envoye.entree == nil)
    }

    @Test func leCompteDuLocatairePart() async throws {
        let route = "POST /bailleur/arrivants"
        let serveur = ServeurParMethode([route: (.created, "[]")])
        let saisie = SaisieArrivant(prepare: .init(locataire: .init(id: 12, nom: "Dominique FICTIF"), lot: 31))
        _ = try await ServiceAPI(transport: { _ in serveur }).enregistrer(saisie, dans: residence())
        let corps = try objet(serveur.corps(de: route))
        #expect(corps["locataire_id"] as? Int == 12 && corps["locataire_nom"] == nil)
    }
}
