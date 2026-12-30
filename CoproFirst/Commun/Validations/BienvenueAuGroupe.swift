// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Le message de bienvenue part aussi au groupe (`BienvenueAuGroupe.svelte`, coprofirst#4342) : la case des gestes
/// où le conseil accueille un arrivant, la validation d'un compte et les Baux. Cochée d'avance (arbitrage n° 131),
/// la seule case de canal ainsi : le conseil confirme en validant, ou la décoche.
struct BienvenueAuGroupe: View {
    @Binding var coche: Bool
    let identifiant: String
    @Environment(\.palette) private var palette

    var body: some View {
        Section {
            Toggle(TextesAuGroupe.libelle, isOn: $coche)
                .tint(palette.primaryPlein)
                .accessibilityIdentifier(identifiant)
        } footer: {
            Text(TextesAuGroupe.aide)
        }
    }
}

/// Les mots du message au groupe, ceux du site.
enum TextesAuGroupe {
    static var libelle: String { Langue.texte("Partager sur le groupe") }
    static var aide: String {
        Langue.texte("""
            Message de bienvenue : le groupe lit le nom et le bâtiment, rien d’autre. Décochez si la personne ne veut \
            pas y être annoncée.
            """)
    }

    /// Ce qu'il est advenu du message (`annonceDuGroupe`), d'après le `groupe` servi : la case cochée n'est pas
    /// l'envoi, et `programme` part en tâche de fond — jamais « envoyé ». Rien quand il n'était pas demandé, ni
    /// pour une issue que l'app ne connaît pas.
    static func annonce(_ groupe: String?) -> PhraseAvis? {
        switch groupe {
        case "programme":
            PhraseAvis(texte: Langue.texte("Le message de bienvenue part vers le groupe."))
        case "deja_envoye":
            PhraseAvis(
                texte: Langue.texte(
                    "Cette personne a déjà eu son message de bienvenue : rien n’est reparti au groupe."),
                ton: .info)
        case "diffusion_eteinte":
            PhraseAvis(
                texte: Langue.texte("La diffusion WhatsApp est désactivée : rien n’est parti au groupe."), ton: .info)
        case "sans_annonce":
            PhraseAvis(
                texte: Langue.texte("L’annonce d’arrivée n’est pas publiée à tous : rien n’est parti au groupe."),
                ton: .info)
        default:
            nil
        }
    }
}
