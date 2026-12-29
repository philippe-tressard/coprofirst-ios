// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI
import Testing

@testable import CoproFirst

/// La première ligne d'une carte de Dossiers ne coupe aucun mot (#839) : « Syn-dic » sur iPhone,
/// « Ur-gent » et « A-004 / 1 » sur la liste de l'iPhone pliable ouvert.
///
/// Le critère : `MesureDeRendu.surUneLigne` (l'aperçu ne lit pas ce `lineLimit(1)` : il a le sien) ;
/// chaque texte, ici, tient en entier sur sa ligne.
@MainActor
struct EnTeteDeCarteTests {
    /// Les cartes : la liste ouverte à côté d'une fiche (iPad, pliable), à sa largeur la plus
    /// étroite puis d'usage ; l'iPhone SE, l'iPhone de 402 points.
    nonisolated private static let largeurs = [Mise.listeMin, Mise.listeIdeale, 375, 402].map { $0 - 2 * Mise.marge }

    private struct Charge: CustomTestStringConvertible, Sendable {
        let langue: Langue
        let date: String
        let mot: String
        var numero = "TK-741143"
        var testDescription: String { "\(date), \(mot)" }
    }

    /// Les mots les plus longs que le serveur sert (`a_la_main`, dans la langue du lecteur), et le
    /// numéro d'une vraie résidence, plus long que ceux des données simulées.
    nonisolated private static let charges = [
        Charge(langue: .fr, date: "il y a 4 heures", mot: "Syndic", numero: "A-0041"),
        Charge(langue: .fr, date: "il y a 23 heures", mot: "Prestataire"),
        Charge(langue: .en, date: "4 hours ago", mot: "Syndic", numero: "A-0041"),
        Charge(langue: .en, date: "23 hours ago", mot: "Managing agent"),
        Charge(langue: .en, date: "yesterday", mot: "Co-owners' council"),
    ]

    private func enTete(_ charge: Charge) -> EnTeteDeCarte {
        EnTeteDeCarte(
            date: charge.date, urgente: true, suites: 12, teinte: .primary,
            main: QuiALaMain(mot: charge.mot, prestataires: nil, statut: "en_cours", suivi: nil),
            numero: charge.numero, langue: charge.langue)
    }

    /// La carte même où le défaut s'est vu : urgente, trois suites, chez le syndic. À la liste la plus
    /// étroite, c'est son titre qui passe à la ligne, comme il le doit.
    @Test(arguments: largeurs.dropFirst())
    func laCarteDuDossier41NeCoupeRien(largeur: CGFloat) throws {
        let affaire = try #require(Apercu.affaires.first { $0.id == 41 })
        #expect(affaire.urgente && affaire.suites > 0 && affaire.quiALaMain?.capsule != nil, "la ligne chargée")
        #expect(try MesureDeRendu.surUneLigne(CarteAffaire(affaire: affaire), largeur: largeur))
    }

    /// Le retrait de la carte, liseré d'une urgence compris.
    nonisolated private static let retrait: CGFloat = 2 * 16 + Mise.lisereUrgent

    @Test(arguments: charges, largeurs)
    private func laLigneLaPlusChargeeNeCoupeRien(charge: Charge, largeur: CGFloat) throws {
        #expect(try MesureDeRendu.surUneLigne(enTete(charge), largeur: largeur - Self.retrait))
    }

    /// À CHAQUE largeur, pas seulement à celles d'usage (#882).
    @Test(arguments: charges)
    private func aucuneLargeurNeCoupeUnMot(charge: Charge) throws {
        let coupees = try stride(from: CGFloat(240), through: 500, by: 1).filter {
            try !MesureDeRendu.surUneLigne(enTete(charge), largeur: $0)
        }
        #expect(coupees.isEmpty)
    }

    /// La plus grande taille avant la colonne, puis la plus grande de toutes : une date y passe à
    /// la ligne entre deux mots, « hier » n'en a qu'un.
    @Test(arguments: [DynamicTypeSize.xxxLarge, .accessibility1, .accessibility5], largeurs)
    func auxGrandesTaillesNonPlus(taille: DynamicTypeSize, largeur: CGFloat) throws {
        for charge in [
            Charge(langue: .fr, date: "hier", mot: "Prestataire"),
            Charge(langue: .en, date: "yesterday", mot: "Managing agent"),
        ] {
            #expect(try MesureDeRendu.surUneLigne(enTete(charge), largeur: largeur - Self.retrait, taille), "\(charge)")
        }
    }

    /// Une carte qui tenait sur une ligne y tient encore.
    @Test func uneLigneLegereResteSurUneLigne() throws {
        func ligne(_ suites: Int, _ mot: String) -> EnTeteDeCarte {
            EnTeteDeCarte(
                date: "la semaine dernière", urgente: false, suites: suites, teinte: .primary,
                main: QuiALaMain(mot: mot, prestataires: nil, statut: "ouvert", suivi: nil), numero: "A-0035")
        }
        let largeur = 402 - 2 * Mise.marge - Self.retrait
        let seule = try MesureDeRendu.hauteur(ligne(0, "CS"), largeur: largeur, .large)
        #expect(try MesureDeRendu.hauteur(ligne(0, ""), largeur: largeur, .large) <= seule)
        let chargee = try MesureDeRendu.hauteur(ligne(12, "Prestataire"), largeur: largeur, .large)
        #expect(chargee > seule, "le témoin : deux rangées")
    }

    /// Le témoin du critère : l'ancienne rangée, qui serrait ses textes, ne le passe pas.
    @Test(arguments: [Langue.fr, .en])
    func leCritereVoitUnMotCoupe(langue: Langue) throws {
        let rangee = HStack(spacing: 8) {
            Text(langue == .fr ? "il y a 4 heures" : "4 hours ago").font(.footnote)
            Text(verbatim: "Urgent").font(.caption.weight(.bold))
            PastilleSuites(nombre: 3, teinte: .primary, langue: langue)
            PastilleDeLaMain(main: QuiALaMain(mot: "Syndic", prestataires: nil, statut: "en_cours", suivi: nil))
            Spacer(minLength: 0)
            Text(verbatim: "A-0041").font(.caption.monospacedDigit())
        }
        #expect(try !MesureDeRendu.surUneLigne(rangee, largeur: Mise.listeIdeale - 2 * Mise.marge - Self.retrait))
    }
}
