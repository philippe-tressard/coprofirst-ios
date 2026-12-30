// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import HTTPTypes
import Testing

@testable import CoproFirst

// L'annuaire du conseil relie une fiche au seul inscrit de ce prénom ET de ce nom (#907, coprofirst#4368) : le nom de
// famille seul donnait parfois à une fiche le compte d'un parent. La règle est au serveur ; ce qui se prouve ici,
// c'est ce que la fiche DEMANDE à chaque frappe et ce qu'elle garde de la réponse (`annuaire-rapprochement.ts`).
// Alix Exemple, Basile Fictif : personnes inventées, celles de `FixturesAnnuaireCS`.

private typealias Saisie = RapprochementEnSaisie

private func residence(_ contrat: VersionContrat) -> Installation {
    Installation(
        adresse: URL(string: "https://annuaire.test")!, nom: "Résidence", aUnLogo: false,
        versionContrat: contrat.description)
}

private let logement = Rapprochement(batimentId: 1, batimentNom: "A", etage: 2, etageLibelle: "2ème étage")

@Suite struct RapprochementEnSaisieTests {
    @Test func leNomDemandeLInscritEtLeLogement() throws {
        var saisie = Saisie(localiser: true, parPrenom: true)
        var lien: Int?
        let question = try #require(saisie.frappe(.nom, prenom: " Alix ", nom: " Exemple ", lien: &lien))
        #expect(question.nom == "Exemple")
        #expect(question.prenom == "Alix")
        #expect(question.localiser)
        var trouve = logement
        trouve.userId = 7
        #expect(saisie.reponse(a: question, trouve, lien: &lien) == trouve, "le logement à poser")
        #expect(lien == 7)
    }

    @Test func unLienTrouveALaFrappeSeRetireALaFrappeSuivante() throws {
        for champ in [ChampDuNom.prenom, .nom] {
            var saisie = Saisie(localiser: false, parPrenom: true)
            var lien: Int?
            let question = try #require(saisie.frappe(.nom, prenom: "Alix", nom: "Exemple", lien: &lien))
            _ = saisie.reponse(a: question, Rapprochement(userId: 7), lien: &lien)
            #expect(lien == 7)
            _ = saisie.frappe(champ, prenom: "Alix", nom: "Modele", lien: &lien)
            #expect(lien == nil, "« Jean » désigne quelqu'un d'autre que « Jean-Baptiste »")
        }
    }

    @Test func unLienEnregistreNeBougePas() throws {
        var saisie = Saisie(localiser: true, parPrenom: true)
        var lien: Int? = 7
        let question = try #require(saisie.frappe(.nom, prenom: "Alix", nom: "Fictif", lien: &lien))
        #expect(lien == 7, "la frappe ne le retire pas")
        _ = saisie.reponse(a: question, Rapprochement(userId: 9), lien: &lien)
        #expect(lien == 7, "et la réponse ne le remplace pas")
        _ = saisie.frappe(.prenom, prenom: "Alex", nom: "Fictif", lien: &lien)
        #expect(lien == 7, "il ne vient toujours pas de la frappe")
    }

    @Test func seulDelierOteUnLienEnregistre() throws {
        var saisie = Saisie(localiser: false, parPrenom: true)
        var lien: Int? = 7
        saisie.delier(&lien)
        #expect(lien == nil)
        let question = try #require(saisie.frappe(.nom, prenom: "Alix", nom: "Exemple", lien: &lien))
        _ = saisie.reponse(a: question, Rapprochement(userId: 7), lien: &lien)
        #expect(lien == 7, "la frappe suivante redemande, et relie")
        saisie.delier(&lien)
        _ = saisie.frappe(.nom, prenom: "Alix", nom: "Exemple", lien: &lien)
        #expect(lien == nil, "délié : plus rien à retirer")
    }

    /// La réponse à une question partie AVANT « Délier » ne relie pas : le lien ne revient pas sous le doigt.
    @Test func delierEcarteLaReponseEnRoute() throws {
        var saisie = Saisie(localiser: true, parPrenom: true)
        var lien: Int? = 7
        let question = try #require(saisie.frappe(.nom, prenom: "Alix", nom: "Exemple", lien: &lien))
        saisie.delier(&lien)
        let logement = saisie.reponse(a: question, Rapprochement(userId: 7, batimentId: 1), lien: &lien)
        #expect(lien == nil, "délié : la réponse en route ne relie pas")
        #expect(logement == nil)
        let suivante = try #require(saisie.frappe(.prenom, prenom: "Alix", nom: "Exemple", lien: &lien))
        #expect(suivante.localiser, "le logement, resté sans réponse, se redemande")
    }

    /// Un prénom corrigé cherche l'inscrit, sans relocaliser.
    @Test func lePrenomNeDemandePasLeLogement() throws {
        var saisie = Saisie(localiser: true, parPrenom: true)
        var lien: Int?
        let duNom = try #require(saisie.frappe(.nom, prenom: nil, nom: "Exemple", lien: &lien))
        #expect(duNom.prenom == nil, "un prénom vide ne part pas")
        #expect(saisie.reponse(a: duNom, logement, lien: &lien) == logement)
        let duPrenom = try #require(saisie.frappe(.prenom, prenom: "Alix", nom: "Exemple", lien: &lien))
        #expect(!duPrenom.localiser, "le logement est déjà là")
        #expect(saisie.reponse(a: duPrenom, Rapprochement(userId: 7), lien: &lien) == nil, "rien à loger")
        #expect(lien == 7)
    }

    /// Le nom attend son logement : la question du prénom, partie avant la réponse, le demande à sa place.
    @Test func lePrenomDemandeLeLogementQueLeNomAttend() throws {
        var saisie = Saisie(localiser: true, parPrenom: true)
        var lien: Int?
        let duNom = try #require(saisie.frappe(.nom, prenom: nil, nom: "Exemple", lien: &lien))
        let duPrenom = try #require(saisie.frappe(.prenom, prenom: "A", nom: "Exemple", lien: &lien))
        #expect(duPrenom.localiser)
        #expect(saisie.reponse(a: duNom, logement, lien: &lien) == nil, "seule la dernière réponse compte")
        #expect(saisie.reponse(a: duPrenom, logement, lien: &lien) == logement)
        let suivante = try #require(saisie.frappe(.prenom, prenom: "Al", nom: "Exemple", lien: &lien))
        #expect(!suivante.localiser, "logé : le prénom ne le redemande plus")
    }

    @Test func leSyndicNeSeLogeJamais() throws {
        var saisie = Saisie(localiser: false, parPrenom: true)
        var lien: Int?
        let question = try #require(saisie.frappe(.nom, prenom: "Alix", nom: "Exemple", lien: &lien))
        #expect(!question.localiser)
    }

    @Test func unNomDeMoinsDeDeuxLettresNeDemandeRien() throws {
        var saisie = Saisie(localiser: false, parPrenom: true)
        var lien: Int?
        let question = try #require(saisie.frappe(.nom, prenom: "Alix", nom: "Ex", lien: &lien))
        _ = saisie.reponse(a: question, Rapprochement(userId: 7), lien: &lien)
        #expect(saisie.frappe(.nom, prenom: "Alix", nom: " E ", lien: &lien) == nil)
        #expect(lien == nil, "mais le lien de la frappe d'avant se retire")
    }

    @Test func deuxFrappesQuiPosentLaMemeQuestionLaReposent() throws {
        var saisie = Saisie(localiser: false, parPrenom: true)
        var lien: Int?
        let une = try #require(saisie.frappe(.nom, prenom: "Alix", nom: "Exemple", lien: &lien))
        let deux = try #require(saisie.frappe(.nom, prenom: "Alix", nom: "Exemple ", lien: &lien))
        #expect(une != deux, "l'espace saisi a retiré le lien : la question repart")
    }

    /// Une résidence sous la porte relie par le nom seul : le prénom n'y demande rien et n'y défait rien.
    @Test func avantLaPorteLePrenomNeDemandeRien() throws {
        var saisie = Saisie(localiser: false, parPrenom: false)
        var lien: Int?
        let question = try #require(saisie.frappe(.nom, prenom: "Alix", nom: "Exemple", lien: &lien))
        _ = saisie.reponse(a: question, Rapprochement(userId: 7), lien: &lien)
        #expect(saisie.frappe(.prenom, prenom: "Alex", nom: "Exemple", lien: &lien) == nil)
        #expect(lien == 7, "le lien trouvé par le nom reste")
        #expect(
            !saisie.sansCorrespondance(prenom: "Alix", nom: "Exemple", lien: nil), "et l'écran n'exige pas de prénom")
    }

    @Test func aucunInscritNeSeDitQuUneFoisLaReponseRecue() throws {
        var saisie = Saisie(localiser: false, parPrenom: true)
        var lien: Int?
        #expect(saisie.sansCorrespondance(prenom: "Basile", nom: "Fictif", lien: nil), "une fiche ouverte sans lien")
        #expect(!saisie.sansCorrespondance(prenom: " ", nom: "Fictif", lien: nil), "sans prénom, rien à dire")
        #expect(!saisie.sansCorrespondance(prenom: "Basile", nom: "F", lien: nil), "ni sous deux lettres du nom")
        #expect(!saisie.sansCorrespondance(prenom: "Basile", nom: "Fictif", lien: 7), "ni quand la fiche est liée")
        let question = try #require(saisie.frappe(.nom, prenom: "Basile", nom: "Exemple", lien: &lien))
        #expect(!saisie.sansCorrespondance(prenom: "Basile", nom: "Exemple", lien: lien), "la question est partie")
        _ = saisie.reponse(a: question, Rapprochement(), lien: &lien)
        #expect(saisie.sansCorrespondance(prenom: "Basile", nom: "Exemple", lien: lien), "le serveur a répondu : aucun")
    }

    /// Le réseau tombe : la saisie reprend la main et l'écran redit « aucun », au lieu de se taire jusqu'à la
    /// frappe suivante. Le logement reste à demander ; l'échec d'une question dépassée ne compte pas.
    @Test func unEchecRendLaMainALaSaisie() throws {
        var saisie = Saisie(localiser: true, parPrenom: true)
        var lien: Int?
        let premiere = try #require(saisie.frappe(.nom, prenom: "Basile", nom: "Fictif", lien: &lien))
        let derniere = try #require(saisie.frappe(.nom, prenom: "Basile", nom: "Exemple", lien: &lien))
        saisie.echec(de: premiere)
        #expect(!saisie.sansCorrespondance(prenom: "Basile", nom: "Exemple", lien: lien), "la dernière est en route")
        saisie.echec(de: derniere)
        #expect(saisie.sansCorrespondance(prenom: "Basile", nom: "Exemple", lien: lien))
        #expect(lien == nil)
        let suivante = try #require(saisie.frappe(.prenom, prenom: "Alix", nom: "Exemple", lien: &lien))
        #expect(suivante.localiser, "le logement n'a pas eu sa réponse : la frappe suivante le redemande")
    }
}

@MainActor private final class Compteur {
    var nombre = 0
}

/// La question d'une frappe, posée après sa pause (`Question.poser`, que joue `RapprochementDeLaSaisie`).
@MainActor
@Suite struct QuestionPoseeTests {
    private let question = Saisie.Question(numero: 1, nom: "Exemple", prenom: "Alix", localiser: true)

    @Test func laReponseRevientApresLaPause() async {
        let issue = await question.poser(apres: .zero) { posee in
            #expect(posee == question)
            return logement
        }
        #expect(issue == .trouve(logement))
    }

    /// Une frappe remplace la question pendant sa pause : elle ne part pas.
    @Test func annuleePendantLaPauseElleNePartPas() async {
        let question = question
        let posees = Compteur()
        let tache = Task { @MainActor in
            await question.poser(apres: .seconds(3600)) { _ in
                posees.nombre += 1
                return logement
            }
        }
        tache.cancel()
        #expect(await tache.value == .annulee)
        #expect(posees.nombre == 0)
    }

    /// Annulée en route, sa réponse ne s'écrit pas — ni son échec : elle n'est plus la question.
    @Test func annuleeEnRouteSaReponseNeComptePas() async {
        let reponse = await question.poser(apres: .zero) { _ in
            withUnsafeCurrentTask { $0?.cancel() }
            return logement
        }
        #expect(reponse == .annulee)
        let echec = await question.poser(apres: .zero) { _ in
            withUnsafeCurrentTask { $0?.cancel() }
            throw ErreurService.horsLigne
        }
        #expect(echec == .annulee)
    }

    @Test func unRefusOuUneCoupureEstUnEchec() async {
        let issue = await question.poser(apres: .zero) { _ in throw ErreurService.horsLigne }
        #expect(issue == .echec)
    }
}

@Suite struct RapprochementServiTests {
    /// L'API simulée répond comme le serveur de la v4.80.0 : l'inscrit par le prénom ET le nom, le logement par le nom.
    @Test func lApiSimuleeRelieParLePrenomEtLeNom() async throws {
        let service = ServiceSimule(delai: .zero)
        let ici = residence(.inscritParPrenom)
        let alix = try await service.rapprochement(nom: "exemple", prenom: "alix", localiser: true, dans: ici)
        #expect(alix.userId == 7)
        #expect(alix.batimentNom == "A")
        let parent = try await service.rapprochement(nom: "Exemple", prenom: "Basile", localiser: true, dans: ici)
        #expect(parent.userId == nil, "un autre prénom du même nom : aucun inscrit")
        #expect(parent.batimentNom == "A", "le logement se lit au nom")
        let sansPrenom = try await service.rapprochement(nom: "Exemple", prenom: nil, localiser: false, dans: ici)
        #expect(sansPrenom.userId == nil, "sans prénom, aucun lien")
    }

    /// La requête RÉELLE : `prenom` part derrière sa porte, et pas vers une résidence au plancher.
    @Test func lePrenomPartDerriereSaPorte() async throws {
        let route = "GET /admin/annuaire/rapprochement"
        // 4.47.0 : le contrat de la v4.80.0, qui lit le prénom, ET de la v4.79.0, qui relierait au nom seul.
        let dessous = VersionContrat(4, 47, 0)
        #expect(VersionContrat.inscritParPrenom == VersionContrat(4, 48, 0))
        for (contrat, attendu) in [(VersionContrat.inscritParPrenom, "Alix"), (dessous, nil), (.plancher, nil)] {
            let serveur = ServeurParMethode([route: (.ok, FixturesAnnuaireCS.rapprochementExemple)])
            let lu = try await ServiceAPI(transport: { _ in serveur })
                .rapprochement(nom: "Exemple", prenom: "Alix", localiser: false, dans: residence(contrat))
            #expect(lu.userId == 7)
            #expect(serveur.parametres(de: route)["prenom"] == attendu)
            #expect(serveur.parametres(de: route)["nom"] == "Exemple")
            #expect(serveur.parametres(de: route)["localiser"] == "false")
        }
    }
}
