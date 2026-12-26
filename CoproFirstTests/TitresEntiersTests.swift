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
/// Un autre texte d'une ligne, aux lettres hautes (l, h, b) : aucun texte ne commence plus haut que lui.
private let autre = "<p>Il habite le hall.</p>"
private let long = "<p>" + String(repeating: "Le prestataire passe voir la gaine technique. ", count: 6) + "</p>"
private let tailles: [DynamicTypeSize] = [.xSmall, .small, .medium, .large, .xLarge, .xxLarge, .xxxLarge]

/// Un iPhone de 393 points : la largeur où le défaut a été vu.
private let ecran = CGSize(width: 393, height: 852)
/// À droite du titre, le chevron et sa marge : sous iOS 27, il bouge d'une fraction de pixel avec le texte.
private let chevron: CGFloat = 52

@MainActor private func alerte(_ titre: String, _ corps: String, lue: Bool = true) -> NotificationRecue {
    NotificationRecue(
        id: 5, type: "ticket_update", titre: titre, corps: corps, lue: lue, urgente: false,
        creeLe: Date(timeIntervalSince1970: 1_790_000_000), lien: "/tickets/41")
}

@MainActor @Observable private final class Boite {
    var alerte: NotificationRecue?
    var ouvre = true
}

/// La liste de la cloche, réduite à sa rangée : le squelette, puis l'alerte. Sans le fond de la carte :
/// ses coins du bas, arrondis, montent jusqu'au titre quand le texte est court.
private struct Cloche: View {
    let boite: Boite

    var body: some View {
        List {
            rangee.listRowBackground(Color.clear)
        }
    }

    @ViewBuilder private var rangee: some View {
        if let alerte = boite.alerte {
            Button {} label: { LigneNotification(notification: alerte, ouvre: boite.ouvre) }.buttonStyle(.plain)
        } else {
            LigneNotification(notification: .squelette).redacted(reason: .placeholder)
        }
    }
}

/// La rangée après chaque geste, de haut en bas, une ligne de pixels par élément.
@MainActor private func dessin(
    _ boite: Boite, _ taille: DynamicTypeSize, puis gestes: [() -> Void] = []
) async throws -> [Data] {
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
    let haut = rangee.convert(rangee.bounds, to: fenetre).minY
    let zone = CGRect(x: 0, y: haut, width: ecran.width - chevron, height: ecran.height - haut)
    return try pixels(UIGraphicsImageRenderer(bounds: zone).image { _ in
        fenetre.drawHierarchy(in: fenetre.bounds, afterScreenUpdates: true)
    })
}

private func pixels(_ image: UIImage) throws -> [Data] {
    let dessinee = try #require(image.cgImage)
    let (largeur, hauteur) = (dessinee.width, dessinee.height)
    var octets = Data(count: largeur * 4 * hauteur)
    try octets.withUnsafeMutableBytes { tampon in
        let contexte = try #require(CGContext(
            data: tampon.baseAddress, width: largeur, height: hauteur, bitsPerComponent: 8,
            bytesPerRow: largeur * 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        contexte.draw(dessinee, in: CGRect(x: 0, y: 0, width: largeur, height: hauteur))
    }
    return (0..<hauteur).map { octets.subdata(in: $0 * largeur * 4..<($0 + 1) * largeur * 4) }
}

/// Le titre et l'heure, ENTIERS : ce qui précède la première ligne de pixels que change un autre texte.
/// Un titre de trois lignes (les plus grandes tailles) y tient donc aussi.
private func titreSeul(de dessin: [Data], sachant autre: [Data]) throws -> ArraySlice<Data> {
    let texte = try #require(zip(dessin, autre).enumerated().first { $0.element.0 != $0.element.1 }?.offset)
    return dessin.prefix(texte)
}

@MainActor private func boite(_ alerte: NotificationRecue?, ouvre: Bool = true) -> Boite {
    let boite = Boite()
    (boite.alerte, boite.ouvre) = (alerte, ouvre)
    return boite
}

/// Le titre attendu : celui de la même alerte, son texte tenant sur une ligne.
@MainActor private func titreAttendu(_ enonce: String, _ taille: DynamicTypeSize) async throws -> ArraySlice<Data> {
    try titreSeul(
        de: await dessin(boite(alerte(enonce, court)), taille),
        sachant: await dessin(boite(alerte(enonce, autre)), taille))
}

@MainActor
@Test(arguments: titres, tailles)
func leTitreDUneAlerteAuTexteCoupeSeLitEnEntier(titre: String, taille: DynamicTypeSize) async throws {
    let attendu = try await titreAttendu(titre, taille)
    #expect(
        try await dessin(boite(alerte(titre, long)), taille).starts(with: attendu), "le titre a perdu une ligne")
}

/// Le témoin : ce dessin voit la fin du titre, sans quoi l'égalité ne prouverait rien.
@MainActor
@Test(arguments: tailles)
func leDessinCompareVoitLaFinDuTitre(taille: DynamicTypeSize) async throws {
    let attendu = try await titreAttendu(titres[0], taille)
    let raccourci = try await dessin(boite(alerte(String(titres[0].dropLast(8)), court)), taille)
    #expect(!raccourci.starts(with: attendu))
}

/// La même chose quand la cloche vit : le squelette remplacé, le chevron venu après, l'alerte lue.
@MainActor
@Test(arguments: [DynamicTypeSize.small, .large])
func leTitreResteEntierQuandLAlerteChange(taille: DynamicTypeSize) async throws {
    let titre = titres[0]
    let attendu = try await titreAttendu(titre, taille)
    let vivante = boite(nil, ouvre: false)
    let obtenu = try await dessin(vivante, taille, puis: [
        { vivante.alerte = alerte(titre, long, lue: false) }, { vivante.ouvre = true },
        { vivante.alerte = alerte(titre, long) },
    ])
    #expect(obtenu.starts(with: attendu), "le titre a perdu une ligne en route")
}

/// L'appui long : l'aperçu que le système serre en hauteur coupe le texte, jamais le titre. Ancré à
/// gauche, sur un fond plein : le titre et le fond de l'aperçu suivent sinon la largeur du texte. Dans une
/// image de même hauteur : d'une hauteur à l'autre, le bord du pictogramme s'arrondit autrement.
@MainActor
@Test(arguments: tailles)
func leTitreDeLApercuResteEntierQuandLaHauteurManque(taille: DynamicTypeSize) throws {
    func apercu(_ titre: String, _ corps: String, hauteur: CGFloat) throws -> [Data] {
        let vue = ApercuDeLAlerte(notification: alerte(titre, corps), palette: .seine)
            .frame(width: ecran.width, height: hauteur, alignment: .topLeading)
            .frame(height: ecran.height, alignment: .top)
            .background(Palette.seine.surface)
            .dynamicTypeSize(taille)
        let rendu = ImageRenderer(content: vue)
        rendu.scale = 3
        return try pixels(#require(rendu.uiImage))
    }
    let titre = titres[0]
    let attendu = try titreSeul(
        de: apercu(titre, court, hauteur: ecran.height), sachant: apercu(titre, autre, hauteur: ecran.height))
    let raccourci = try apercu(String(titre.dropLast(8)), court, hauteur: ecran.height)
    #expect(!raccourci.starts(with: attendu), "le témoin : la fin du titre se voit")
    #expect(try apercu(titre, long, hauteur: 160).starts(with: attendu))
}
