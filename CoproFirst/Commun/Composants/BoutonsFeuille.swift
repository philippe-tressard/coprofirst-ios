// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Le pied d'une feuille de saisie, en barre d'outils : « Annuler » et le verbe de
/// soumission (« Enregistrer » par défaut — `PiedFormulaire` du site), remplacé par
/// « Enregistrement… » pendant l'envoi. `identifiant` sert aux tests d'interface.
struct BoutonsFeuille: ToolbarContent {
    let envoi: Bool
    var libelle = TextesFeuille.enregistrer
    /// Ce que le bouton DIT pendant l'envoi (#893, « Envoi… ») ; `nil` : la roue seule.
    var envoiEcrit: String?
    /// Faux tant que le formulaire n'est pas assez rempli pour partir.
    var actif = true
    let identifiant: String
    /// Ce que fait « Annuler » quand il ne ferme pas d'office : demander, devant une saisie commencée (#943).
    var annuler: (() -> Void)?
    let envoyer: () async -> Void
    @Environment(\.dismiss) private var fermer
    @Environment(EnvoisDeFeuille.self) private var envois: EnvoisDeFeuille?

    var body: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button(TextesFeuille.annuler) { if let annuler { annuler() } else { fermer() } }
        }
        ToolbarItem(placement: .confirmationAction) {
            if envoi, let envoiEcrit {
                Button(envoiEcrit) {}.fontWeight(.semibold).disabled(true)
            } else if envoi {
                ProgressView().accessibilityLabel(TextesFeuille.enCours)
            } else {
                Button(libelle) {
                    Task {
                        await envoyer()
                        envois?.fini()
                    }
                }
                    .fontWeight(.semibold)
                    .disabled(!actif)
                    .gesteEnLigne()
                    .accessibilityIdentifier(identifiant)
            }
        }
    }
}

/// Les envois finis d'une feuille : un refus redit à l'identique ne change aucun état, c'est
/// l'envoi qui dit à `FeuilleDeSaisie` de le remontrer (#903).
@Observable @MainActor
final class EnvoisDeFeuille {
    private(set) var finis = 0

    func fini() { finis += 1 }
}

/// Les mots du pied de formulaire, écrits une fois (`PiedFormulaire.svelte`).
enum TextesFeuille {
    static var annuler: String { Langue.texte("Annuler") }
    static var enregistrer: String { Langue.texte("Enregistrer") }
    static var enCours: String { Langue.texte("Enregistrement…") }
}
