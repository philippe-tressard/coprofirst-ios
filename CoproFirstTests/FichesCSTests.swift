// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import Testing

@testable import CoproFirst

/// Espace CS › Fiches (#746, #765) : la porte du contrat, la requête de la recherche, et ce que les fiches lisent.
@Suite struct FichesCSTests {
    private func residence(contrat: String? = nil) -> Installation {
        var residence = ServiceSimule.residence
        residence.versionContrat = contrat
        return residence
    }

    // Un oubli de conformité casse le build.
    private let services: [any ServiceFiches] = [ServiceAPI(), ServiceSimule()]

    @Test func laPorteSOuvreAuContratDesFiches() {
        #expect(!residence().sert(.fiches), "contrat inconnu : fermée")
        #expect(!residence(contrat: "3.32.0").sert(.fiches), "la démo en v4.22.0")
        #expect(!residence(contrat: "3.36.0").sert(.fiches), "sans l'auteur d'un dossier, requis (#755)")
        #expect(!residence(contrat: "3.41.0").sert(.fiches), "avant les champs que ses types portent (#764)")
        #expect(!residence(contrat: "4.1.0").sert(.fiches), "avant la fiche d'une personne sans compte (#765)")
        #expect(residence(contrat: "4.4.0").sert(.fiches))
    }

    // MARK: - La recherche

    @Test func lesFiltresRetenusPartentEtEuxSeuls() async throws {
        let route = "GET /admin/fiches/recherche"
        let serveur = ServeurParMethode([route: (.ok, FixturesFiches.lots)])
        let service = ServiceAPI(transport: { _ in serveur })
        _ = try await service.rechercherFiches(CriteresFiches(), dans: residence())
        #expect(serveur.parametres(de: route) == ["objet": "personnes", "a_verifier": "false"])

        var criteres = CriteresFiches(objet: .lots)
        criteres.batiment = "2"
        criteres.etage = "-1"
        criteres.nature = "logement"
        criteres.lien = .bailleur
        criteres.bail = false
        criteres.badge = true
        criteres.aVerifier = true
        _ = try await service.rechercherFiches(criteres, dans: residence())
        #expect(
            serveur.parametres(de: route) == [
                "objet": "lots", "batiment": "2", "etage": "-1", "nature": "logement", "lien": "bailleur",
                "bail": "false", "badge": "true", "a_verifier": "true",
            ])
    }

    /// Le filtre « Lien » dit les mots du site (table `typesLien`, #771), dans chaque valeur du contrat.
    @MainActor @Test func leFiltreLienDitLesMotsDuSite() {
        let dits = Components.Schemas.TypeLien.allCases.map { FiltresFiches.libelle($0) }
        #expect(dits == ["Copropriétaire résident", "Copropriétaire bailleur", "Locataire", "Mandataire (gestion)"])
    }

    @Test func effacerGardeCeQuOnCherche() {
        var criteres = CriteresFiches(objet: .lots)
        #expect(!criteres.filtres)
        criteres.bail = false
        #expect(criteres.filtres, "« Sans bail en cours » est un filtre, pas une absence")
        criteres.effacer()
        #expect(criteres == CriteresFiches(objet: .lots))
    }

    @Test func unePersonneSansCompteOuvreSaFiche() throws {
        let lignes = try FixturesFiches.trouvees(.personnes).lignes
        #expect(lignes.map(\.cible) == [.personne(11), .personne(12), .sansCompte("bail-8")])
        #expect(lignes[2].sansCompte && lignes[2].sousTitre == nil, "la pastille le dit déjà")
        #expect(FicheAOuvrir(type: "immeuble", id: 1) == nil, "un type inconnu ne s'ouvre pas")
        let sansReference = Components.Schemas.LigneRecherche(
            id: 31, sansCompte: true, titre: "Désirée MODÈLE", _type: "lot")
        #expect(FicheTrouvee(sansReference).cible == .lot(31), "sans référence servie : le lot")
    }

    @Test func laFrappeLitLeTitreEtLesLiens() throws {
        let trouvees = try FixturesFiches.trouvees(.personnes)
        #expect(trouvees.lignes(contenant: "modele 31").map(\.titre) == ["Désirée MODÈLE"])
        #expect(trouvees.lignes(contenant: "").count == 3)
        #expect(trouvees.lignes(contenant: "introuvable").isEmpty)
    }

    // MARK: - Les fiches

    @Test func tousLesOccupantsDUnLotSeLisent() throws {
        let fiche = try #require(try FixturesFichesPersonne.fiche(12))
        let lot = try #require(fiche.lots.first)
        #expect(lot.occupants.map(\.nom) == ["Dominique FICTIF", "Désirée MODÈLE"])
        #expect(lot.occupants.map(\.sansCompte) == [false, true])
        #expect(lot.occupants[1].nomSitue.contains(TextesBadgesCS.sansCompte))
        #expect(lot.occupants.map(\.fiche) == [.personne(12), .sansCompte("bail-8")])
        #expect(fiche.demandeDeProfil)
        #expect(fiche.compte.derniereConnexion == nil)
    }

    @Test func leBailDitSaPeriodeEtSesObjets() throws {
        let bail = try #require(try FixturesFichesPersonne.fiche(12)?.baux.first)
        #expect(bail.sortie == "2029-02-28", "pas de sortie réelle : la prévue")
        #expect(bail.objetsEtNotes == "2 × Clé de la porte palière\nBail meublé.")
        #expect(bail.bailleur.fiche == .personne(13))
    }

    @Test func lAccesALaCommunauteSeDitSurLeCodeServi() throws {
        var compte = try #require(try FixturesFichesPersonne.fiche(12)).compte
        #expect(TextesFiches.accesCommunaute(compte) == "Suspension jusqu’au 31 janv. 2027")
        compte.exclusion = "definitif"
        #expect(TextesFiches.accesCommunaute(compte) == "Exclusion définitive")
        compte.exclusion = nil
        #expect(TextesFiches.accesCommunaute(compte) == "Accès ouvert")
        compte.exclusion = "autre"
        #expect(TextesFiches.accesCommunaute(compte) == ReplisServis.etat)
    }

    @Test func unBadgeGardeSonLotEtCeQueLeConseilEnLit() throws {
        let acces = try #require(try FixturesFichesPersonne.fiche(11)?.acces.first)
        #expect(acces.lotId == 15)
        #expect(acces.acces.type == .vigik)
        #expect(acces.acces.exceptionCS)
        #expect(acces.acces.commentaire == "Ouvre aussi le local vélos.")
    }

    // MARK: - Les personnes qu'une carte nomme (#755)

    @Test func unLotPartageNommeSesCoproprietaires() throws {
        let lot = try #require(try FixturesFichesPersonne.fiche(11)?.lots.first)
        #expect(lot.coproprietaires.map(\.fiche) == [.personne(11), .personne(13)], "la personne comprise")
        #expect(lot.noms.map(\.libelle).suffix(2) == [TextesFiches.coproprietaire, TextesFiches.coproprietaire])
        #expect(NomDeFiche.ouvrables(lot.noms, depuis: .personne(11)))
    }

    // MARK: - Une personne sans compte (#765)

    @Test func laFicheSansCompteDitToutCeQuOnSait() async throws {
        let route = "GET /admin/fiches/sans-compte/bail-8"
        let serveur = ServeurParMethode([route: (.ok, FixturesFichesSansCompte.desiree)])
        let fiche = try await ServiceAPI(transport: { _ in serveur }).ficheSansCompte("bail-8", dans: residence())
        #expect(fiche.nomAffiche == "Désirée MODÈLE")
        #expect(fiche.liens == ["Locataire", "Copropriétaire"])
        #expect(fiche.courriels.count == 2 && fiche.telephones == ["01 99 00 00 31"])
        #expect(fiche.sources.map(TextesFiches.source) == ["Un bail en cours", "Le fichier des lots"])
        #expect(TextesFiches.source("autre") == ReplisServis.valeur)
        #expect(fiche.avertissement?.hasPrefix("Lots réunis par le nom") == true)
        #expect(fiche.lots.map(\.id) == [31, 450] && fiche.baux.map(\.id) == [8])
    }

    /// Inscrite, ou son bail terminé, sa référence ne répond plus : la phrase d'une fiche introuvable.
    @Test func uneReferencePerimeeSeDit() async throws {
        let serveur = ServeurParMethode([
            "GET /admin/fiches/sans-compte/bail-9": (.notFound, #"{"detail": "Fiche introuvable"}"#)
        ])
        for service in [ServiceAPI(transport: { _ in serveur }), ServiceSimule(delai: .zero)] as [any ServiceFiches] {
            do {
                _ = try await service.ficheSansCompte("bail-9", dans: residence())
                Issue.record("une référence périmée ne rend pas de fiche")
            } catch {
                #expect(ErreurService.depuis(error) == .introuvable)
            }
        }
    }

    /// Un compte passe avant la référence, comme sur le site ; sans l'un ni l'autre, le nom seul.
    @Test func unePersonneNommeeMeneASaFiche() {
        #expect(PersonneDeFiche(compte: 11, reference: "bail-8", nom: "A").fiche == .personne(11))
        #expect(PersonneDeFiche(reference: "fichier-34", nom: "A").fiche == .sansCompte("fichier-34"))
        #expect(PersonneDeFiche(nom: "A").fiche == nil)
    }

    /// Ni la personne qu'on lit, ni un nom sans fiche ne s'ouvrent : la carte reste un seul lien.
    @Test func ceQuiNeSOuvrePasLaisseLaCarteEntiere() {
        let noms = [PersonneDeFiche(compte: 11, nom: "Camille EXEMPLE"), PersonneDeFiche(nom: "Désirée MODÈLE")]
            .map { NomDeFiche(libelle: TextesFiches.occupant, personne: $0) }
        #expect(!NomDeFiche.ouvrables(noms, depuis: .personne(11)))
        #expect(NomDeFiche.ouvrables(noms, depuis: .lot(15)))
        #expect(!NomDeFiche.ouvrables([], depuis: .lot(15)))
    }

    @Test func chaquePorteurDUnBadgeALaSienne() throws {
        var acces = try #require(try FixturesFichesLot.fiche(15)?.acces.first)
        #expect(acces.porteurs.map(\.nom) == ["Camille EXEMPLE", "Alix MODÈLE"])
        #expect(acces.cible(.porteur) == nil, "à deux, la carte n'en choisit pas un")
        #expect(acces.noms(.porteur).count == 2)
        #expect(acces.cible(.lot) == .lot(15) && acces.noms(.lot).count == 2)

        acces.porteurs = [PersonneDeFiche(compte: 13, nom: "Alix MODÈLE")]
        #expect(acces.cible(.porteur) == .personne(13), "le seul nommé, pas celui de `porteur_id`")
        #expect(acces.noms(.porteur).isEmpty)

        acces.porteurs = []
        #expect(acces.cible(.porteur) == .personne(11), "sans liste : `porteur_id`")
        #expect(acces.noms(.lot).isEmpty, "le nom servi reste dans la carte")
    }

    @Test func lAuteurDUnDossierMeneASaFiche() throws {
        let dossier = try #require(try FixturesFichesPersonne.fiche(11)?.dossiers.first)
        #expect(dossier.auteur?.fiche == .personne(12))
        let sansNom = Components.Schemas.AffaireFiche(
            auteur: .init(nom: ""), auteurNom: "Désirée MODÈLE", creeLe: .now, id: 1, numero: "A-1",
            statut: "ouvert", titre: "Fuite")
        #expect(DossierDeFiche(sansNom).auteur == PersonneDeFiche(nom: "Désirée MODÈLE"), "le nom servi, sans lien")
    }

    @Test func leLotDitSonEtageEntierEtSesTantiemes() throws {
        let fiche = try #require(try FixturesFichesLot.fiche(15))
        #expect(fiche.situation == "Bât. A" + Separateur.point + "2ème étage")
        #expect(fiche.tantiemes.count == 1)
        #expect(fiche.tantiemes[0].hasPrefix("Charges générales : 120 / 10"))
        #expect(try FixturesFichesLot.fiche(999) == nil)
    }

    @Test func leMandataireSansCompteEtLeCompteTechniqueNeSeConfondentPas() throws {
        let mandat = try #require(try FixturesFichesLot.fiche(31)?.mandats.first)
        #expect(mandat.mandataire.sansCompte)
        // Ni compte ni source : un compte technique, que rien ne qualifie.
        #expect(!PersonneDeFiche(Components.Schemas.PersonneLiee(nom: "Compte technique")).sansCompte)
    }
}
