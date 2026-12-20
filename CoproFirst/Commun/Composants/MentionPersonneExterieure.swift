// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// **Qui a l'accès en main, hors de tout compte** — la personne extérieure à qui le lot l'a
/// confié (#720, coprofirst#3777) : « Personne extérieure » en pastille grise, « Infirmière —
/// Camille EXEMPLE », puis son téléphone et son courriel, touchables, s'ils ont été donnés.
///
/// Un seul rendu, pour le copropriétaire (Mes lots & accès) et pour le conseil (Espace CS ›
/// Badges & télécommandes) — `MentionPersonneExterieure.svelte` du site : deux rendus du même
/// objet divergeraient au premier champ ajouté.
struct MentionPersonneExterieure: View {
    let personne: PersonneExterieure
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 6) { entete }
                VStack(alignment: .leading, spacing: 4) { entete }
            }
            if let numero = personne.telephone, let lien = LienDeContact.appel(numero) {
                Link(destination: lien) { Label(numero, systemImage: "phone") }
                    .frame(minHeight: Mise.cible, alignment: .leading)
            }
            if let adresse = personne.courriel, let lien = LienDeContact.courriel(adresse) {
                Link(destination: lien) { Label(adresse, systemImage: "envelope") }
                    .frame(minHeight: Mise.cible, alignment: .leading)
            }
        }
        .font(.subheadline)
        .tint(palette.primary)
    }

    @ViewBuilder
    private var entete: some View {
        PastilleTeinte(libelle: TextesPersonneExterieure.titre, badge: "badge-gray", compacte: true)
        Text(verbatim: "\(personne.fonction)\(Separateur.tiret)\(personne.nom)")
            .foregroundStyle(palette.text)
    }
}

/// Les mots de la personne extérieure, ceux du site (`ConfierBadge.svelte`,
/// `ChampsPersonneExterieure.svelte`, `MentionPersonneExterieure.svelte`) — « access fob »
/// en anglais, jamais « fob » seul : le glossaire du serveur.
enum TextesPersonneExterieure {
    static var titre: String { Langue.texte("Personne extérieure") }
    static var confier: String { Langue.texte("Confier") }
    static var modifier: String { Langue.texte("Modifier la personne") }
    static var reprendre: String { Langue.texte("Reprendre") }
    static var confie: String { Langue.texte("Badge confié") }
    static var repris: String { Langue.texte("Badge repris") }
    static var reprendreQuestion: String {
        Langue.texte("La personne extérieure a rendu le badge ? Sa fiche sera effacée.")
    }
    static var fonction: String { Langue.texte("Fonction") }
    static var fonctionIndication: String { Langue.texte("Infirmière, fils, plombier…") }
    static var nom: String { Langue.texte("Nom") }
    static var telephone: String { Langue.texte("Téléphone") }
    static var courriel: String { Langue.texte("Courriel") }
    static var aide: String {
        Langue.texte("""
            Lu par le conseil syndical et les copropriétaires du lot seulement. \
            La fiche s'efface dès que le badge est repris ou change de mains.
            """)
    }
}
