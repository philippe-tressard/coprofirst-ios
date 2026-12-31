// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Tout ce qu'une tuile ouverte montre (#582), de haut en bas : sa rubrique, son titre, son texte
/// entier, puis ses photos en rangée (`PhotosLues`, #928) — `DefilementDeLecture` les fait passer
/// sous les yeux. Ce que la mise en avant de #429 montrait, retirée, sans hauteur imposée ni texte réduit.
struct ContenuDeLecture: View {
    let tuile: TuileDuHall
    let diffusion: DiffusionDuFil
    let defilement: DefilementDeLecture
    @Environment(\.palette) private var palette

    var body: some View {
        Group {
            switch tuile {
            case .alertes(let alertes): TuileAlertes(alertes: alertes, agrandie: true)
            case .urgence(let element), .carte(let element): pourElement(element)
            case .epingles(let elements): epingles(elements)
            case .sondage(let sondage):
                communaute(
                    "sondage_ouvert", titre: sondage.question, compteur: EcranDeHall.compteur(sondage),
                    detail: sondage.detail)
            case .idee(let idee):
                communaute(
                    "idee", titre: idee.titre, compteur: EcranDeHall.soutiens(idee.soutiens), detail: idee.detail)
            case .annonce(let annonce): pourAnnonce(annonce)
            case .alerte(let alerte): AlerteLueView(alerte: alerte)
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .foregroundStyle(tuile.surPlein ? palette.surPlein : palette.text)
    }

    private func pourElement(_ element: ElementDuHall) -> some View {
        let urgent = element.registre == .urgent
        return VStack(alignment: .leading, spacing: 18) {
            EnTeteDeTuile(libelle: urgent ? EcranDeHall.urgent : element.nature.libelle, icone: element.nature.icone)
                .foregroundStyle(urgent ? palette.surPlein : palette[keyPath: element.nature.couleur])
            Text(element.titre).font(.titre(.title2))
            LigneDuLieu(element: element)
            texte(element.detail, teinte: urgent ? palette.surPlein : palette.primary)
            photos
        }
    }

    /// Les épinglés l'un sous l'autre, chacun avec son QR code.
    private func epingles(_ elements: [ElementDuHall]) -> some View {
        VStack(alignment: .leading, spacing: MiseTV.joint * 2) {
            EnTeteDeTuile(libelle: EcranDeHall.epingle, icone: "pin").foregroundStyle(palette.jauneTexte)
            ForEach(elements) { element in
                HStack(alignment: .top, spacing: MiseTV.joint * 2) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(element.titre).font(.titre(.title3))
                        LigneDuLieu(element: element).foregroundStyle(palette.textMuted)
                        texte(element.detail, teinte: palette.primary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    CodeQRView(
                        adresse: diffusion.adresse(element.lien), cote: MiseTV.codeQR * 1.4, titre: element.titre)
                }
            }
        }
    }

    private func communaute(_ type: String, titre: String, compteur: String, detail: String?) -> some View {
        let nature = NaturesDuFil.parType[type] ?? .inconnue
        return VStack(alignment: .leading, spacing: 18) {
            EnTeteDeTuile(libelle: nature.libelle, icone: nature.icone)
                .foregroundStyle(palette[keyPath: nature.couleur])
            Text(titre).font(.titre(.title2))
            Text(compteur).font(.title3.weight(.semibold).monospacedDigit())
            texte(detail, teinte: palette.primary)
        }
    }

    private func pourAnnonce(_ annonce: AnnonceALaUne) -> some View {
        let nature = NaturesDuFil.parType["annonce"] ?? .inconnue
        return VStack(alignment: .leading, spacing: 18) {
            EnTeteDeTuile(libelle: nature.libelle, icone: nature.icone)
                .foregroundStyle(palette[keyPath: nature.couleur])
            Text(annonce.titre).font(.titre(.title2))
            if let prix = AnnoncePrix.texte(annonce) {
                Text(prix).font(.title3.weight(.semibold).monospacedDigit())
            }
            if let auteur = annonce.auteur {
                Text(EcranDeHall.parAuteur(auteur)).font(.headline).foregroundStyle(palette.textMuted)
            }
            texte(annonce.detail, teinte: palette.primary)
            photos
        }
    }

    @ViewBuilder private var photos: some View {
        if let photos = tuile.photos {
            PhotosLues(source: photos.source, diffusion: diffusion, defilement: defilement)
        }
    }

    @ViewBuilder
    private func texte(_ detail: String?, teinte: Color) -> some View {
        if let detail {
            TexteRiche(html: detail).font(.body).tint(teinte).frame(maxWidth: MiseTV.mesure, alignment: .leading)
        }
    }
}

extension TuileDuHall {
    /// Une tuile sur fond plein (l'urgence) : son texte en blanc.
    var surPlein: Bool {
        if case .urgence = self { return true }
        return false
    }

    /// Les photos que son ouverture montre ; `nil` sans photo. Les épinglés, réunis, n'en montrent pas.
    var photos: (source: SourcePhoto, nombre: Int)? {
        let (source, nombre): (SourcePhoto, Int)
        switch self {
        case .urgence(let element), .carte(let element): (source, nombre) = (.element(element.id), element.photos.count)
        case .annonce(let annonce): (source, nombre) = (.annonce(annonce.id), annonce.photos.count)
        case .alertes, .epingles, .sondage, .idee, .alerte: return nil
        }
        return nombre > 0 ? (source, nombre) : nil
    }

    /// Le lien de son QR code, quand elle n'en a qu'un ; les alertes se lisent dans l'app, les
    /// épinglés portent chacun le leur.
    var lienUnique: (lien: String, titre: String)? {
        switch self {
        case .urgence(let element), .carte(let element): (element.lien, element.titre)
        case .sondage(let sondage): (sondage.lien, sondage.question)
        case .idee(let idee): (idee.lien, idee.titre)
        case .annonce(let annonce): (annonce.lien, annonce.titre)
        case .alertes, .epingles, .alerte: nil
        }
    }
}

/// Le fond d'une tuile ouverte : celui de sa tuile, en plus grand.
extension Palette {
    func fond(de tuile: TuileDuHall) -> Color {
        switch tuile {
        case .alertes: infoFond
        case .urgence: dangerPlein
        case .epingles: jauneFond
        case .carte, .alerte: surface
        case .sondage: self[keyPath: (NaturesDuFil.parType["sondage_ouvert"] ?? .inconnue).fond]
        case .idee: self[keyPath: (NaturesDuFil.parType["idee"] ?? .inconnue).fond]
        case .annonce: self[keyPath: (NaturesDuFil.parType["annonce"] ?? .inconnue).fond]
        }
    }
}
