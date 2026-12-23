// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Un locataire et ses baux : son nom et le statut du premier bail, ses coordonnées, puis un
/// rendu par bail. Écrite une fois pour « Gestion locative » et « Mes lots » (#605), qui lisent
/// le même `GroupesDeBaux.Groupe`.
///
/// Les deux rendus divergent, et c'est déclaré (`standards/11` §14) : « Gestion locative »
/// (`Rendu.location`) montre chaque bail en entier, séparé d'un trait, le nom en intitulé ;
/// « Mes lots » (`Rendu.bailleur`), une liste de lots dense, préfixe le nom de 👤 et serre la
/// pastille — les rendus livrés avant le lot, gardés tels quels.
struct CarteDeLocataire<Detail: View>: View {
    enum Rendu { case location, bailleur }

    let groupe: GroupesDeBaux.Groupe
    let rendu: Rendu
    /// Le geste du conseil qui vise la PERSONNE, sous son nom (#760) ; `nil` : aucun.
    var accueillir: (() -> Void)?
    @ViewBuilder let detail: (Bail) -> Detail
    @Environment(\.palette) private var palette

    var body: some View {
        let premier = groupe.baux[0]
        let statut = LibellesAcces.statutBail(premier.statut)
        Carte {
            VStack(alignment: .leading, spacing: rendu == .location ? 12 : 10) {
                HStack(alignment: .firstTextBaseline) {
                    nom(premier.nomLocataire)
                    Spacer(minLength: 8)
                    PastilleTeinte(libelle: statut.libelle, badge: statut.badge, compacte: rendu == .bailleur)
                }
                CoordonneesView(email: premier.locataireEmail, telephone: premier.locataireTelephone)
                if let accueillir {
                    Button(action: accueillir) {
                        Text(TextesBienvenue.bouton).multilineTextAlignment(.leading).frame(minHeight: Mise.cible)
                    }
                    .font(.subheadline.weight(.semibold))
                    .accessibilityIdentifier("bail.bienvenue.\(premier.id)")
                }
                ForEach(groupe.baux) { bail in
                    if rendu == .location { Divider() }
                    detail(bail)
                }
            }
        }
    }

    @ViewBuilder private func nom(_ nom: String) -> some View {
        switch rendu {
        case .location:
            Text(nom).font(.headline).foregroundStyle(palette.text).accessibilityAddTraits(.isHeader)
        case .bailleur:
            Text("👤 \(nom)").font(.headline).foregroundStyle(palette.text)
        }
    }
}
