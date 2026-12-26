// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Ce qu'un onglet d'une page à onglets reçoit du cadre (`CadreAOnglets`).
struct ContexteOnglet {
    let installation: Installation
    /// Le service de la session : chaque onglet y cherche SON protocole
    /// (`service as? any ServiceComptesCS`), déclaré dans son dossier.
    let service: any ServiceCoproFirst
    let droits: DroitsOnglet
    /// La phrase brève qui suit un geste (`avisEphemere`, posé par le cadre) :
    /// `avis.dire(…)`, jamais lue par l'onglet.
    let avis: AvisDuGeste
    /// Augmente à chaque « tirer pour actualiser » : un onglet relit par `.task(id:)`.
    let actualisation: Int
}

/// Un onglet d'une page à onglets (Espace CS, Paramétrage) : une vue qui se construit
/// depuis son contexte.
///
/// Elle rend son CONTENU (le cadre porte le défilement, la barre d'onglets et le
/// descriptif) et peut poser ses propres boutons de barre d'outils (`.toolbar`).
@MainActor
protocol OngletDePage: View {
    init(contexte: ContexteOnglet)
}

/// Les phrases que les pages à onglets et le registre des menus partagent, écrites une fois
/// (#604) : un onglet sans service, une page ou un onglet que l'app ne porte pas encore.
enum TextesOnglets {
    static var espaceSurLeSite: String { Langue.texte("Ouvrir l’Espace CS sur le site") }
    static var serviceAbsent: String { Langue.texte("Cet onglet n'est pas disponible avec cette résidence.") }
    static func bientot(_ nom: String) -> String {
        Langue.texte("« \(nom) » arrive dans une prochaine version de l'app.")
    }
}

/// Un onglet de l'Espace CS que la résidence ouverte ne sert pas encore à l'app : la phrase, et le site.
struct OngletPlusTard: View {
    let titre: String
    let texte: String
    let identifiant: String
    let installation: Installation
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            NoteAcces(titre: titre, texte: texte, pictogramme: "hourglass")
                .accessibilityIdentifier(identifiant)
            Link(destination: CheminDuSite.adresse(page: "espace-cs", sur: installation.adresse)) {
                Label(TextesOnglets.espaceSurLeSite, systemImage: "arrow.up.forward.square")
                    .font(.subheadline.weight(.semibold))
                    .frame(minHeight: Mise.cible)
            }
            .tint(palette.primary)
        }
    }
}

/// Un onglet du site que l'app ne porte pas encore : il le dit, sans écran vide.
struct OngletBientot: View {
    let onglet: OngletDuSite

    var body: some View {
        ContentUnavailableView(
            "Bientôt", systemImage: "hourglass",
            description: Text(TextesOnglets.bientot(onglet.libelle)))
    }
}
