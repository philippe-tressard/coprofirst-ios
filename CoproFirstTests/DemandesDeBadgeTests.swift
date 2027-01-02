// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import Testing

@testable import CoproFirst

/// Une demande de badge, de son motif à son suivi (#908, coprofirst#4370) : ce qui part, ce qui se lit,
/// ce que la demande coûtera, et « Ma liste est à jour ».
@Suite struct DemandesDeBadgeTests {
    private static let envoi = "POST /acces/commandes"
    private static let liste = "GET /acces/mes-commandes"

    private let residence = ServiceSimule.residence

    /// Le motif choisi part en `raison`, le commentaire en `motif`.
    @Test func leMotifEtLeCommentairePartentAChacunLeurChamp() async throws {
        let cree = #"""
            {"id": 40, "user_id": 1, "lot_id": 15, "type": "vigik", "quantite": 1, "motif": "Après 18 h.",
             "statut": "en_attente", "cree_le": "2026-12-30T10:00:00Z"}
            """#
        let serveur = ServeurParMethode([Self.envoi: (.created, cree)])
        let service = ServiceAPI(transport: { _ in serveur })
        let demande = DemandeAcces(type: .vigik, lotId: 15, motif: " Après 18 h. ", raison: .perte)
        try await service.demander(demande, dans: residence)
        let corps = try #require(serveur.corps(de: Self.envoi))
        let lu = try #require(try JSONSerialization.jsonObject(with: corps) as? [String: Any])
        #expect(lu["raison"] as? String == "perte" && lu["motif"] as? String == "Après 18 h.")
    }

    /// Mes demandes dans l'ordre servi ; les libellés servis s'affichent tels quels.
    @Test func leSuiviSeLitCommeIlEstServi() async throws {
        let serveur = ServeurParMethode([Self.liste: (.ok, FixturesDemandesDeBadge.mesCommandes)])
        let lues = try await ServiceAPI(transport: { _ in serveur }).mesDemandes(residence)
        #expect(lues == (try FixturesDemandesDeBadge.demandes()), "le même branchement que l'API simulée")
        #expect(lues.map(\.id) == [34, 31, 27, 19], "l'ordre servi")
        let recue = try #require(lues.first)
        #expect(recue.suivi == "recue" && recue.suiviLibelle == "Reçue" && recue.aVerifier)
        #expect(recue.commentaire == "Je suis présent le soir, après 18 h." && recue.raison == "perte")
        #expect(recue.objet == "Badge Vigik" && recue.lot == "Logement 21 (lot 15)")
        #expect(lues[1].objet == "2 × Télécommande parking" && lues[1].codes == ["417D5927", "417D5928"])
        #expect(lues[2].remise == "Dans votre boîte aux lettres le 10 décembre 2026.")
        #expect(lues[3].motifRefus == "Une seule télécommande par place de parking." && lues[3].raison == nil)
        #expect(lues.map(\.saisieParLeConseil) == [false, true, false, false])
        #expect(lues.map(\.suivi) == ["recue", "en_preparation", "remise", "refusee"], "le code servi, gardé")
    }

    /// Les motifs offerts sont ceux du contrat, dans son ordre ; une raison servie que l'app ne connaît pas se
    /// dit « non précisé », comme le site.
    @Test func lesMotifsSontCeuxDuContrat() {
        #expect(RaisonDemande.allCases.map(\.rawValue) == ["perte", "vol", "supplementaire"])
        #expect(RaisonDemande.libelle(servie: "echange") == TextesDemandesDeBadge.nonPrecise)
        #expect(RaisonDemande.libelle(servie: "vol") == TextesDemandesDeBadge.vol)
    }

    /// Les quatre cas du site (`phraseFacturation`) : le montant suit la quantité, et sans prix réglé le
    /// propriétaire ne lit rien — jamais « gratuit ».
    @Test func ceQueLaDemandeCoutera() throws {
        let proprietaire = try FixturesDemandesDeBadge.conditionsLues(locataire: false)
        let deux = try #require(proprietaire.annonce(type: .vigik, quantite: 2))
        #expect(deux.titre == TextesDemandesDeBadge.vousFacture(FormatsDuSite.montant(centimes: 5000)))
        #expect(deux.suite == nil)
        #expect(proprietaire.annonce(type: .telecommande, quantite: 1) == nil, "aucun prix réglé")
        let locataire = try FixturesDemandesDeBadge.conditionsLues(locataire: true)
        let badge = try #require(locataire.annonce(type: .vigik, quantite: 1))
        #expect(badge.titre == TextesDemandesDeBadge.bailleurFacture(FormatsDuSite.montant(centimes: 2500)))
        #expect(badge.suite == TextesDemandesDeBadge.bailleurPrevenu)
        let telecommande = try #require(locataire.annonce(type: .telecommande, quantite: 1))
        #expect(telecommande.titre == TextesDemandesDeBadge.bailleurFactureSansPrix)
    }

    /// La route des conditions porte le lot choisi, et se lit par le type généré.
    @Test func lesConditionsSeDemandentPourLeLot() async throws {
        let route = "GET /acces/commandes/conditions"
        let serveur = ServeurParMethode([route: (.ok, FixturesDemandesDeBadge.conditionsDuLocataire)])
        let lues = try await ServiceAPI(transport: { _ in serveur }).conditionsDeDemande(lot: 450, dans: residence)
        #expect(serveur.parametres(de: route) == ["lot_id": "450"])
        #expect(lues == ConditionsDemande(prixCentimes: ["vigik": 2500], factureAuBailleur: true))
    }

    /// Le serveur simulé fait ce que fait le serveur : une demande envoyée entre « Reçue » en tête de liste, et
    /// « Ma liste est à jour » ne se dit qu'une fois, là où le conseil l'a demandé.
    @Test func laDemandeEntreRecueEtLaListeSeConfirmeUneFois() async throws {
        let service = ServiceSimule(delai: .zero)
        let demande = DemandeAcces(type: .telecommande, lotId: 450, quantite: 2, motif: "", raison: .supplementaire)
        try await service.demander(demande, dans: residence)
        let apres = try await service.mesDemandes(residence)
        let entree = try #require(apres.first)
        #expect(apres.count == 5 && entree.suivi == "recue" && entree.raison == "supplementaire")
        #expect(entree.commentaire == nil && entree.quantite == 2)

        try await service.listeVerifiee(34, dans: residence)
        #expect(try await service.mesDemandes(residence).first { $0.id == 34 }?.aVerifier == false)
        for sansDemande in [34, 31] {
            await #expect(throws: ErreurService.self) {
                try await service.listeVerifiee(sansDemande, dans: residence)
            }
        }
    }

    /// Le refus du serveur garde sa phrase.
    @Test func unRefusDeLaListeGardeSaPhrase() async {
        let route = "POST /acces/mes-commandes/34/liste-verifiee"
        let phrase = "Le conseil ne vous a pas demandé de vérifier vos badges"
        let serveur = ServeurParMethode([route: (.conflict, #"{"detail": "\#(phrase)"}"#)])
        do {
            try await ServiceAPI(transport: { _ in serveur }).listeVerifiee(34, dans: residence)
            Issue.record("un 409 devait lever")
        } catch {
            #expect(ErreurService.depuis(error).phrase == phrase)
        }
    }
}
