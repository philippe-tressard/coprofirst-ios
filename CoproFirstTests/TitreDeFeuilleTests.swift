// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI
import Testing

@testable import CoproFirst

// #911 — le titre d'une feuille de saisie se lit en entier : en barre s'il y tient, sinon en tête du contenu. Mesuré
// sur les captures d'un iPhone de 402 points (iOS 27.2) : « Nouvelle fiche » et « Photo de profil » y tiennent entre
// « Annuler » et « Enregistrer », « Corriger la fiche » s'y coupait (« Corriger la fic… »).

private let iPhone: CGFloat = 402
private let iPad: CGFloat = 704

@MainActor
private func enTete(_ titre: String, _ largeur: CGFloat?, _ taille: DynamicTypeSize = .large,
                    verbe: String = "Enregistrer") -> Bool {
    TitreDeFeuille.enTete(titre, verbe: verbe, largeur: largeur, taille: taille)
}

@MainActor
@Suite struct TitreDeFeuilleTests {
    @Test(arguments: ["Nouvelle fiche", "Photo de profil", "Fiche", "Suite"])
    func unTitreCourtResteDansLaBarre(titre: String) {
        #expect(!enTete(titre, iPhone))
    }

    @Test(arguments: ["Corriger la fiche", "Nouveau membre CS", "Nouveau membre Syndic", "Nouvelle demande d'accès"])
    func unTitreQueLaBarreCouperaitPasseEnTete(titre: String) {
        #expect(enTete(titre, iPhone), "coupé sur un iPhone")
        #expect(!enTete(titre, iPad), "entier sur un iPad")
    }

    /// Un iPhone étroit en laisse moins, un verbe court davantage : ni la largeur ni le bouton ne se supposent.
    @Test func laPlaceSuitLaLargeurEtLeVerbe() {
        #expect(enTete("Photo de profil", 375))
        #expect(!enTete("Corriger la fiche", iPhone, verbe: "Oui"))
    }

    @Test func leTexteAgrandiFaitPasserLeTitreEnTete() {
        #expect(enTete("Nouvelle fiche", iPhone, .xxxLarge))
        #expect(enTete("Fiche", iPad, .accessibility1), "aux tailles d'accessibilité, toujours (#900)")
    }

    /// Avant la première mesure, rien ne bouge : la barre le garde.
    @Test func sansLargeurLaBarreGardeLeTitre() {
        #expect(!enTete("Corriger la fiche", nil))
    }
}
