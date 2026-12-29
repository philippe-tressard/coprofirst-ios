// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI
import Testing

@testable import CoproFirst

/// La première ligne de la fiche d'un dossier, et les rangées de même forme, ne coupent aucun mot au
/// très grand texte (#882) : « Urgent » s'y écrivait une lettre par ligne.
@MainActor
struct PremiereLigneDeFicheTests {
    /// La fiche à côté d'une liste, l'iPhone SE, l'iPhone de 402 points ; l'urgence a son retrait.
    nonisolated private static let largeurs: [CGFloat] = [320, 375, 402].map { $0 - 2 * Mise.marge - 12 }
    nonisolated private static let tailles: [DynamicTypeSize] = [.large, .xxxLarge, .accessibility1, .accessibility5]

    /// La ligne la plus chargée : urgente, épinglée, archivée, et son état.
    private func dossier(_ etat: String = "Syndic", charge: Bool = true) -> DetailAffaire {
        DetailAffaire(
            id: 41, numero: "A-0041", titre: "", description: "", categorie: "panne", statut: "en_cours",
            urgente: charge, creeLe: .now, auteur: nil, lieu: nil, suites: [], epingle: charge, archivee: charge,
            statutLibelle: etat)
    }

    @Test(arguments: largeurs, tailles)
    func aucunMotCoupe(largeur: CGFloat, taille: DynamicTypeSize) throws {
        for dansLaColonne in [false, true] {
            let ligne = PremiereLigneDeFiche(affaire: dossier()).environment(\.dansLaColonneDeFiche, dansLaColonne)
            #expect(try MesureDeRendu.surUneLigne(ligne, largeur: largeur, taille), "colonne : \(dansLaColonne)")
        }
    }

    /// À CHAQUE largeur : juste assez large, la rangée partageait sa place à parts égales, blanc
    /// compris, et coupait un mot qui tenait.
    @Test(arguments: [DynamicTypeSize.large, .xxxLarge])
    func aucuneLargeurNeCoupeUnMot(taille: DynamicTypeSize) throws {
        for dansLaColonne in [false, true] {
            let ligne = PremiereLigneDeFiche(affaire: dossier()).environment(\.dansLaColonneDeFiche, dansLaColonne)
            let coupees = try stride(from: CGFloat(200), through: 600, by: 1).filter {
                try !MesureDeRendu.surUneLigne(ligne, largeur: $0, taille)
            }
            #expect(coupees.isEmpty, "colonne : \(dansLaColonne)")
        }
    }

    /// À la taille ordinaire rien ne change : une seule rangée, l'état au bord droit.
    @Test func aLaTailleOrdinaireToutTientSurUneRangee() throws {
        let largeur = 402 - 2 * Mise.marge
        let ligne = PremiereLigneDeFiche(affaire: dossier("Chez le syndic"))
        let pastille = PastilleStatut(statut: "en_cours", libelle: "Syndic")
        #expect(
            try MesureDeRendu.hauteur(ligne, largeur: largeur) == MesureDeRendu.hauteur(pastille, largeur: largeur))
    }

    @Test(arguments: largeurs, tailles)
    func leSuiviDuConseilNeCoupeRien(largeur: CGFloat, taille: DynamicTypeSize) throws {
        let affaire = AffaireSuivie(
            id: 41, numero: "A-0041", titre: "", statut: "en_cours", libelleStatut: "Syndic", libelleCategorie: "Panne",
            ouverteLe: "2027-01-02", ageJours: 3, anciennete: "recente", apercu: "", apercuIA: false, aEvolue: false,
            motifEvolution: nil, etatVisite: nil)
        let vue = EtatDuSuivi(affaire: affaire, entretien: false)
        #expect(try MesureDeRendu.surUneLigne(vue, largeur: largeur - 32, taille))
    }

    /// La date d'un message passe à la ligne entre ses mots : « interne » n'ajoute au plus que sa
    /// propre ligne, là où, serrée, elle s'écrivait une lettre par ligne.
    @Test(arguments: largeurs, tailles)
    func interneNAjouteQueSaLigneAuMessage(largeur: CGFloat, taille: DynamicTypeSize) throws {
        func enTete(interne: Bool) throws -> CGFloat {
            let message = MessageAffaire(
                id: 1, contenu: "", date: .now, deMoi: true, nom: nil, qualite: nil, interne: interne, pieces: .aucune)
            return try MesureDeRendu.hauteur(EnTeteDeMessage(message: message), largeur: largeur - 60, taille)
        }
        let pastille = PastilleTeinte(libelle: "interne", badge: "badge-yellow", compacte: true)
        let saLigne = try MesureDeRendu.hauteur(pastille, largeur: largeur, taille) + 6
        #expect(try enTete(interne: true) <= enTete(interne: false) + saLigne)
    }

    @Test(arguments: largeurs, tailles)
    func maReponseAuSondageNeCoupeRien(largeur: CGFloat, taille: DynamicTypeSize) throws {
        #expect(try MesureDeRendu.surUneLigne(MaReponse(libelle: "Vert"), largeur: largeur, taille))
    }

    /// Le témoin du critère : l'ancienne rangée, qui serrait ses textes, ne le passe pas.
    @Test func leCritereVoitUnMotCoupe() throws {
        let rangee = HStack(spacing: 8) {
            Text(verbatim: "Dossier").font(.caption.weight(.bold))
            Label("Urgent", systemImage: "exclamationmark.triangle.fill").font(.caption.weight(.bold))
            Spacer(minLength: 0)
            PastilleStatut(statut: "en_cours", libelle: "Syndic")
        }
        #expect(try !MesureDeRendu.surUneLigne(rangee, largeur: 402 - 2 * Mise.marge - 12, .accessibility5))
    }
}
