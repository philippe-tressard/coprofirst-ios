// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Les caractéristiques d'un lot (`CaracteristiquesLot.svelte`), dans l'ordre du
/// site : ce que la carte met avant, puis Type, Étage, Superficie, Porte ou place,
/// Nom courant, Désignation du règlement, Situé dans, Desservi par — puis ce que le propriétaire doit savoir.
struct CaracteristiquesDuLot: View {
    let lot: LotDuCompte
    var avant: [(String, String)] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(lignes.enumerated()), id: \.offset) { _, ligne in
                LigneFiche(libelle: ligne.0, valeur: ligne.1)
            }
            if let alertes = lot.alertes, !alertes.isEmpty {
                ConstatsDuLot(constats: alertes).padding(.top, 4)
            }
        }
    }

    var lignes: [(String, String)] {
        var lignes = avant
        if lot.type != nil { lignes.append((Langue.texte("Type"), lot.typeLu)) }
        if let etage = lot.etageLu { lignes.append((Langue.texte("Étage"), etage)) }
        // ⚠️ Le site écrit ici la valeur brute (« 64.5 m² ») et `fmtNombre` dans la vue
        // du bailleur (« 64,5 m² ») : l'app suit `fmtNombre` partout — écart signalé
        // dans le coprofirst#2507.
        if let superficie = lot.superficie {
            lignes.append((Langue.texte("Superficie"), "\(FormatsDuSite.nombre(superficie)) m²"))
        }
        if let usage = lot.numeroUsage, !usage.isEmpty { lignes.append((Langue.texte("Porte ou place"), usage)) }
        if let nom = lot.nomCourant { lignes.append((Langue.texte("Nom courant"), nom)) }
        if let mention = lot.designationReglement {
            lignes.append((Langue.texte("Désignation du règlement"), mention))
        }
        if let situe = lot.perimetres("situe_dans") { lignes.append((Langue.texte("Situé dans"), situe)) }
        if let desservi = lot.perimetres("desservi_par") { lignes.append((Langue.texte("Desservi par"), desservi)) }
        return lignes
    }
}

/// Les constats d'un lot (`ConstatsLots.svelte`) : ce qui bloque d'abord. `avecLots` : ce
/// que chacun cite, sous son message — un écart du parc des accès, où le lot n'est pas sous
/// les yeux (Badges & télécommandes, #3702) ; tous, quand le site s'arrête à douze.
struct ConstatsDuLot: View {
    let constats: [ConstatDuLot]
    var avecLots = false
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(ordonnes, id: \.self) { constat in
                let teinte =
                    TablesAcces.gravites.first { $0.code == constat.gravite }?.teinte ?? .brut(ReplisServis.valeur)
                VStack(alignment: .leading, spacing: 4) {
                    PastilleTeinte(libelle: teinte.libelle, badge: teinte.badge, compacte: true)
                    Text(constat.message).font(.subheadline).foregroundStyle(palette.text)
                    if avecLots, let citation = Self.citation(constat) {
                        Text(citation).font(.footnote).foregroundStyle(palette.textMuted)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    /// « Lots 110, 112 · télécommande TC-0003 » — la ligne d'aide du site : « Lot » ne
    /// précède que des lots, puis les objets sans lot (#691) ; rien quand il ne cite rien.
    nonisolated static func citation(_ constat: ConstatDuLot) -> String? {
        let objets = constat.objets.isEmpty ? nil : constat.objets.joined(separator: ", ")
        guard !constat.lots.isEmpty else { return objets }
        let libelle = constat.lots.count > 1 ? Langue.texte("Lots") : Langue.texte("Lot")
        let lots = "\(libelle) \(constat.lots.joined(separator: ", "))"
        return objets.map { lots + Separateur.point + $0 } ?? lots
    }

    private var ordonnes: [ConstatDuLot] {
        let rang = { (code: String) in TablesAcces.gravites.firstIndex { $0.code == code } ?? 9 }
        return constats.sorted { rang($0.gravite) < rang($1.gravite) }
    }
}

/// Une carte de lot : son intitulé (« Bât. A / Logement 21 (lot 15) »), un complément en tête, ses
/// caractéristiques, un pied.
struct CarteLot<Complement: View, Pied: View>: View {
    let lot: LotDuCompte
    var avant: [(String, String)] = []
    @ViewBuilder var complement: () -> Complement
    @ViewBuilder var pied: () -> Pied
    @Environment(\.palette) private var palette

    var body: some View {
        Carte {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    Text(lot.intitule)
                        .font(.headline)
                        .foregroundStyle(palette.text)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 8)
                    complement()
                }
                CaracteristiquesDuLot(lot: lot, avant: avant)
                pied()
            }
        }
    }
}

extension CarteLot where Complement == EmptyView, Pied == EmptyView {
    init(lot: LotDuCompte, avant: [(String, String)] = []) {
        self.init(lot: lot, avant: avant, complement: { EmptyView() }, pied: { EmptyView() })
    }
}
