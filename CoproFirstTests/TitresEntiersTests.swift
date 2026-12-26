// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Observation
import SwiftUI
import Testing
import UIKit

@testable import CoproFirst

// Le titre d'une alerte se lit en entier dans la cloche (#834). Le défaut ne venait qu'avec un texte
// coupé à trois lignes : la rangée avait la bonne HAUTEUR, le titre y perdait une ligne. Aucun cadre ne
// le voit : on compare le DESSIN du haut de la rangée à celui de la même alerte au texte court.

private let titres = [
    "Nouveau dossier : demande du détail des charges",
    "Nouveau dossier : demande du détail des charges de chauffage",
]
private let court = "<p>Bonjour.</p>"
private let long = "<p>" + String(repeating: "Le prestataire passe voir la gaine technique. ", count: 6) + "</p>"
private let tailles: [DynamicTypeSize] = [.xSmall, .small, .medium, .large, .xLarge, .xxLarge, .xxxLarge]

/// Un iPhone de 393 points : la largeur où le défaut a été vu.
private let ecran = CGSize(width: 393, height: 852)

@MainActor private func alerte(_ titre: String, _ corps: String, lue: Bool = true) -> NotificationRecue {
    NotificationRecue(
        id: 5, type: "ticket_update", titre: titre, corps: corps, lue: lue, urgente: false,
        creeLe: Date(timeIntervalSince1970: 1_790_000_000), lien: "/tickets/41")
}

@MainActor @Observable private final class Boite {
    var alerte: NotificationRecue?
    var ouvre = true
}

/// La liste de la cloche, réduite à sa rangée : le squelette, puis l'alerte.
private struct Cloche: View {
    let boite: Boite

    var body: some View {
        List {
            if let alerte = boite.alerte {
                Button {} label: { LigneNotification(notification: alerte, ouvre: boite.ouvre) }.buttonStyle(.plain)
            } else {
                LigneNotification(notification: .squelette).redacted(reason: .placeholder)
            }
        }
    }
}

/// Le haut de la rangée, titre et heure compris, après chaque geste.
@MainActor private func dessin(
    _ boite: Boite, _ taille: DynamicTypeSize, puis gestes: [() -> Void] = []
) async throws -> Data {
    let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
    let fenetre = UIWindow(windowScene: scene)
    fenetre.frame = CGRect(origin: .zero, size: ecran)
    fenetre.rootViewController = UIHostingController(rootView: Cloche(boite: boite).dynamicTypeSize(taille))
    fenetre.isHidden = false
    defer { fenetre.isHidden = true }
    for geste in [{}] + gestes {
        geste()
        fenetre.layoutIfNeeded()
        try await Task.sleep(for: .milliseconds(150))
    }
    func cellule(_ vue: UIView) -> UIView? {
        vue is UICollectionViewCell ? vue : vue.subviews.lazy.compactMap(cellule).first
    }
    let rangee = try #require(cellule(fenetre))
    return try haut(rangee.convert(rangee.bounds, to: fenetre).origin, taille) {
        fenetre.drawHierarchy(in: fenetre.bounds, afterScreenUpdates: true)
    }
}

/// Deux lignes de titre sous la marge de la rangée : le texte, qui change, reste dehors.
@MainActor private func haut(
    _ origine: CGPoint, _ taille: DynamicTypeSize, _ dessiner: () -> Void
) throws -> Data {
    let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(taille))
    let ligne = UIFont.preferredFont(forTextStyle: .body, compatibleWith: traits).lineHeight
    let zone = CGRect(x: 0, y: origine.y, width: ecran.width, height: 20 + 2 * ligne)
    return try #require(UIGraphicsImageRenderer(bounds: zone).image { _ in dessiner() }.pngData())
}

@MainActor private func boite(_ alerte: NotificationRecue?, ouvre: Bool = true) -> Boite {
    let boite = Boite()
    (boite.alerte, boite.ouvre) = (alerte, ouvre)
    return boite
}

@MainActor
@Test(arguments: titres, tailles)
func leTitreDUneAlerteAuTexteCoupeSeLitEnEntier(titre: String, taille: DynamicTypeSize) async throws {
    let attendu = try await dessin(boite(alerte(titre, court)), taille)
    #expect(try await dessin(boite(alerte(titre, long)), taille) == attendu, "le titre a perdu une ligne")
}

/// Le témoin : ce dessin voit la seconde ligne du titre, sans quoi l'égalité ne prouverait rien.
@MainActor
@Test(arguments: tailles)
func leDessinCompareVoitLaSecondeLigneDuTitre(taille: DynamicTypeSize) async throws {
    let entier = try await dessin(boite(alerte(titres[0], court)), taille)
    #expect(try await dessin(boite(alerte(String(titres[0].dropLast(8)), court)), taille) != entier)
}

/// La même chose quand la cloche vit : le squelette remplacé, le chevron venu après, l'alerte lue.
@MainActor
@Test(arguments: [DynamicTypeSize.small, .large])
func leTitreResteEntierQuandLAlerteChange(taille: DynamicTypeSize) async throws {
    let titre = titres[0]
    let attendu = try await dessin(boite(alerte(titre, court)), taille)
    let vivante = boite(nil, ouvre: false)
    let obtenu = try await dessin(vivante, taille, puis: [
        { vivante.alerte = alerte(titre, long, lue: false) }, { vivante.ouvre = true },
        { vivante.alerte = alerte(titre, long) },
    ])
    #expect(obtenu == attendu, "le titre a perdu une ligne en route")
}

/// L'appui long : l'aperçu que le système serre en hauteur coupe le texte, jamais le titre.
@MainActor
@Test(arguments: tailles)
func leTitreDeLApercuResteEntierQuandLaHauteurManque(taille: DynamicTypeSize) throws {
    func apercu(_ corps: String, hauteur: CGFloat) throws -> Data {
        let vue = ApercuDeLAlerte(notification: alerte(titres[0], corps), palette: .seine)
            .frame(width: ecran.width, height: hauteur, alignment: .top)
            .dynamicTypeSize(taille)
        let image = try #require(ImageRenderer(content: vue).uiImage)
        return try haut(.zero, taille) { image.draw(at: .zero) }
    }
    #expect(try apercu(long, hauteur: 160) == apercu(long, hauteur: 900))
}
