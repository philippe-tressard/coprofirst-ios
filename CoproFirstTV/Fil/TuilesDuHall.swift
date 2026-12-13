// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Une tuile de la grille (#429), à sa place : son titre et deux lignes de texte (#582, la
/// maquette retenue). Le texte entier, les photos et le QR code s'ouvrent d'un clic
/// (`LectureDeTuileView`) ; seule l'urgence garde son QR code sur la tuile.
struct TuileView: View {
    let tuile: TuileDuHall
    let diffusion: DiffusionDuFil
    @Environment(\.palette) private var palette

    var body: some View {
        Group {
            switch tuile {
            case .alertes(let alertes): TuileAlertes(alertes: alertes).surfaceDeTuile(palette.infoFond)
            case .urgence(let element): urgence(element)
            case .epingles(let elements): epingles(elements)
            case .sondage(let sondage):
                communaute(
                    "sondage_ouvert", texte: (sondage.question, sondage.detail),
                    // Sur la tuile, la clôture prend la place de l'appel : la ligne ne tient pas les trois.
                    compteur: EcranDeHall.votants(sondage.votants),
                    appel: EcranDeHall.cloture(sondage) ?? EcranDeHall.voterDansLApp)
            case .idee(let idee):
                communaute(
                    "idee", texte: (idee.titre, idee.detail), compteur: EcranDeHall.soutiens(idee.soutiens),
                    appel: EcranDeHall.soutenirDansLApp)
            case .annonce(let annonce): AnnonceView(annonce: annonce)
            case .carte(let element): CarteDuHallView(element: element)
            case .alerte(let alerte): LigneDAlerte(alerte: alerte)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    /// Rouge plein, comme l'urgence du Fil du site : la seule tuile qui garde son QR code (la
    /// maquette retenue, #582) — on l'ouvre souvent depuis son téléphone. Ses photos se comptent,
    /// elles se voient à l'ouverture.
    private func urgence(_ element: ElementDuHall) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: MiseTV.joint) {
                VStack(alignment: .leading, spacing: 8) {
                    EnTeteDeTuile(libelle: EcranDeHall.urgent, icone: element.nature.icone)
                    TitreEtTexte(titre: element.titre, detail: element.detail, police: .headline.weight(.bold))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                CodeQRView(adresse: diffusion.adresse(element.lien), cote: MiseTV.codeQR, titre: element.titre)
            }
            Spacer(minLength: 0)
            if let ligne = element.ligne(debut: element.echeance) {
                Text(ligne).font(.caption.weight(.semibold)).lineLimit(1)
            }
        }
        .foregroundStyle(palette.surPlein)
        .surfaceDeTuile(palette.dangerPlein)
    }

    /// Fond doré pâle : les épinglés réunis, chacun avec son texte quand la tuile le tient, son
    /// titre seul sinon — tout se lit à l'ouverture (#582).
    private func epingles(_ elements: [ElementDuHall]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            EnTeteDeTuile(libelle: EcranDeHall.epingle, icone: "pin")
                .foregroundStyle(palette.jauneTexte)
            // Toute la hauteur qui reste lui est proposée : sinon, partagée avec un espaceur, elle
            // retombait aux titres seuls alors que les détails tenaient.
            // Jusqu'à cinq épinglés (`PLAFOND_EPINGLES` du site) : tous avec leur texte, puis les
            // premiers avec le leur et « +N », puis les titres seuls.
            // UN seul `ForEach`, à identifiants uniques : deux listes aux mêmes identifiants dans un
            // `ViewThatFits` font tomber SwiftUI sur une précondition (plantage au lancement).
            let formes = [true, false].flatMap { details in
                stride(from: elements.count, through: 1, by: -1).map { (details: details, montres: $0) }
            }
            ViewThatFits(in: .vertical) {
                ForEach(formes.indices, id: \.self) { rang in
                    let forme = formes[rang]
                    lignesEpinglees(
                        Array(elements.prefix(forme.montres)), details: forme.details,
                        reste: elements.count - forme.montres)
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
        .foregroundStyle(palette.text)
        .surfaceDeTuile(palette.jauneFond)
    }

    private func lignesEpinglees(_ elements: [ElementDuHall], details: Bool, reste: Int = 0) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(elements) { element in
                VStack(alignment: .leading, spacing: 2) {
                    Text(element.titre).font(.headline).lineLimit(1)
                    if details, let detail = element.detail {
                        Text(TexteDuSite.apercu(detail)).font(.subheadline).foregroundStyle(palette.textMuted)
                            .lineLimit(2)
                    }
                }
            }
            if reste > 0 {
                Text(EcranDeHall.autresEpingles(reste))
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(palette.jauneTexte)
            }
        }
    }

    /// Un sondage, une idée : la teinte de sa rubrique au Fil, son texte, son compteur.
    private func communaute(
        _ type: String, texte: (titre: String, detail: String?), compteur: String, appel: String
    ) -> some View {
        let nature = NaturesDuFil.parType[type] ?? .inconnue
        return VStack(alignment: .leading, spacing: 8) {
            EnTeteDeTuile(libelle: nature.libelle, icone: nature.icone)
                .foregroundStyle(palette[keyPath: nature.couleur])
            TitreEtTexte(titre: texte.titre, detail: texte.detail, police: .callout.weight(.semibold))
                .layoutPriority(1)
            Spacer(minLength: 0)
            // L'appel tombe quand la ligne ne le tient pas (un très grand texte) : le compteur reste.
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(compteur).font(.headline.monospacedDigit())
                    Text(appel).font(.caption).foregroundStyle(palette.textMuted)
                }
                Text(compteur).font(.headline.monospacedDigit())
            }
            .lineLimit(1)
        }
        .foregroundStyle(palette.text)
        .surfaceDeTuile(palette[keyPath: nature.fond])
    }
}

/// La petite annonce : son texte, son prix, son auteur ; ses photos à l'ouverture.
private struct AnnonceView: View {
    let annonce: AnnonceALaUne
    @Environment(\.palette) private var palette

    var body: some View {
        let nature = NaturesDuFil.parType["annonce"] ?? .inconnue
        VStack(alignment: .leading, spacing: 8) {
            EnTeteDeTuile(libelle: nature.libelle, icone: nature.icone)
                .foregroundStyle(palette[keyPath: nature.couleur])
            TitreEtTexte(titre: annonce.titre, detail: annonce.detail, police: .headline).layoutPriority(1)
            Spacer(minLength: 0)
            // L'appel, puis l'auteur, tombent quand la ligne ne les tient pas : le prix reste.
            ViewThatFits(in: .horizontal) {
                pied(auteur: true, appel: true)
                pied(auteur: true, appel: false)
                pied(auteur: false, appel: false)
            }
            .lineLimit(1)
        }
        .foregroundStyle(palette.text)
        .surfaceDeTuile(palette[keyPath: nature.fond])
    }
}

extension AnnonceView {
    private func pied(auteur avecAuteur: Bool, appel: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            if let prix = AnnoncePrix.texte(annonce) { Text(prix).font(.callout.monospacedDigit()) }
            if avecAuteur, let auteur = annonce.auteur {
                Text(EcranDeHall.parAuteur(auteur)).font(.caption).foregroundStyle(palette.textMuted)
            }
            if appel {
                Spacer(minLength: MiseTV.joint)
                Text(EcranDeHall.repondreDansLApp).font(.caption).foregroundStyle(palette.textMuted)
            }
        }
    }
}

/// Le prix d'une annonce, sur la tuile et à son ouverture.
enum AnnoncePrix {
    /// « 180,00 €, à débattre » ; rien pour un don ou une recherche.
    static func texte(_ annonce: AnnonceALaUne) -> String? {
        guard let centimes = annonce.prixCentimes else { return nil }
        let montant = FormatsDuSite.montant(centimes: centimes)
        return annonce.negociable ? "\(montant), \(EcranDeHall.aDebattre)" : montant
    }
}

/// Le libellé d'une tuile, en capitales, précédé du pictogramme de sa rubrique (Lucide, traduit).
struct EnTeteDeTuile: View {
    let libelle: String
    let icone: String

    var body: some View {
        Label(libelle, systemImage: Pictogrammes.symbole(icone))
            .font(.caption.weight(.bold))
            .textCase(.uppercase)
            .tracking(Mise.approcheLibelle * 2)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
    }
}

/// Le délai et le lieu servis d'un élément, sur une ligne : « J-2 · Parking ». Une carte du
/// carrousel porte déjà son délai en tête : le lieu seul.
struct LigneDuLieu: View {
    let element: ElementDuHall
    var avecEcheance = true

    var body: some View {
        let morceaux = [avecEcheance ? element.echeance : nil, element.lieu].compactMap { $0 }
        if !morceaux.isEmpty {
            Text(morceaux.joined(separator: Separateur.point)).font(.caption.weight(.semibold)).lineLimit(1)
        }
    }
}

extension View {
    /// Le fond, le dedans et l'arrondi d'une tuile ; ce qui n'y tient pas (un très grand texte)
    /// reste dans la tuile, jamais sur la voisine.
    func surfaceDeTuile(_ fond: Color) -> some View {
        padding(MiseTV.dedans)
            // Un minimum nul : la tuile prend la place que lui donne sa rangée, pas celle de son texte.
            .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .topLeading)
            .background(fond)
            .clipShape(.rect(cornerRadius: MiseTV.rayon, style: .continuous))
    }
}

/// Le titre d'une tuile, puis deux lignes de son texte (#582) — le titre sur une ligne quand les
/// deux n'y tiennent pas, le titre seul au très grand texte : le texte entier se lit à l'ouverture.
struct TitreEtTexte: View {
    let titre: String
    let detail: String?
    let police: Font

    var body: some View {
        ViewThatFits(in: .vertical) {
            VStack(alignment: .leading, spacing: 4) {
                Text(titre).font(police).lineLimit(2)
                if let apercu {
                    Text(apercu).font(.callout).opacity(0.85).lineLimit(2)
                }
            }
            if let apercu {
                VStack(alignment: .leading, spacing: 4) {
                    Text(titre).font(police).lineLimit(1)
                    Text(apercu).font(.callout).opacity(0.85).lineLimit(2)
                }
            }
            Text(titre).font(police).lineLimit(2)
        }
    }

    private var apercu: String? {
        detail.map(TexteDuSite.apercu).flatMap { $0.isEmpty ? nil : $0 }
    }
}
