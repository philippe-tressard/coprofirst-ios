// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

#if DEBUG
import Observation
import SwiftUI

/// Le chemin d'une demande d'ouverture du Fil (`Parcours.aOuvrir`), en Debug seul (#350) :
/// qui la pose, quel Fil apparaît ou disparaît, sous quelle présentation, et qui la consomme
/// — trouvée ou non. En CI, sur iPad, la demande `-ouvrir` se perd parfois ENTIÈRE ; le
/// prochain rouge dira laquelle de ces étapes a eu lieu.
///
/// Rien de personnel : des identifiants opaques d'éléments (`sondage_ouvert:3`), un numéro
/// de Fil, une présentation. Le journal reste en mémoire et, sous `-journal-fil`, se lit
/// dans un élément caché (`journal.fil`) que l'arbre imprimé à l'échec d'un test
/// d'interface porte — aucun module de plus (`os` serait à déclarer, #19).
@MainActor @Observable
final class JournalDuFil {
    static let commun = JournalDuFil()
    static let plafond = 40

    private(set) var lignes: [String] = []
    @ObservationIgnored private var fils = 0

    /// Un numéro par Fil construit : distingue le Fil qui consomme de celui qui s'affiche.
    func nouveauFil() -> Int {
        fils += 1
        return fils
    }

    func noter(_ ligne: String) {
        lignes.append(ligne)
        if lignes.count > Self.plafond { lignes.removeFirst(lignes.count - Self.plafond) }
    }
}

/// L'élément caché qui porte le journal, sous `-journal-fil` seulement.
struct JournalDuFilCache: View {
    private let journal = JournalDuFil.commun

    var body: some View {
        if ProcessInfo.processInfo.arguments.contains("-journal-fil") {
            Color.clear.frame(width: 1, height: 1)
                .accessibilityElement()
                .accessibilityLabel(journal.lignes.joined(separator: " | "))
                .accessibilityIdentifier("journal.fil")
        }
    }
}
#endif
