// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Qui a la main sur un dossier, SERVI (coprofirst#4056, contrat 4.17.0 : `a_la_main`,
/// `prestataires_en_main`) — le pied de la gouttière du site (#819). L'app ne compose ni le mot ni
/// les noms ; le code de l'état ne choisit que la teinte. `nil` : une installation antérieure, et la
/// carte garde sa pastille d'état.
struct QuiALaMain: Hashable, Sendable {
    /// « CS », « Syndic », « Résolu »… ; vide : une actualité sans suivi n'est chez personne.
    let mot: String
    /// « Otis, Schindler » quand le dossier est chez eux ; vide sinon.
    let prestataires: String
    /// Le code de l'état affiché (`etatAffiche` du site) : le suivi d'une actualité, sinon le statut.
    let etat: String
    /// Absorbée par un autre dossier : l'état reçu n'est pas le sien.
    let fusionnee: Bool

    init?(mot: String?, prestataires: String?, statut: String?, suivi: String?, fusionnee: Bool = false) {
        guard let mot else { return nil }
        self.mot = mot
        self.prestataires = prestataires ?? ""
        self.etat = suivi ?? statut ?? ""
        self.fusionnee = fusionnee
    }

    /// Le mot de la capsule ; `nil` : chez personne, aucune capsule.
    var capsule: String? {
        guard !mot.isEmpty else { return nil }
        return fusionnee ? Langue.texte("Fusionné") : mot
    }

    /// La teinte de la capsule : grise pour un dossier absorbé, celle de l'état sinon.
    var teinte: String { fusionnee ? "" : etat }

    /// Les prestataires à nommer au pied de la carte ; `nil` : aucune pastille.
    var noms: String? { fusionnee || prestataires.isEmpty ? nil : prestataires }

    /// Ce que VoiceOver ajoute à une carte : la main, puis les prestataires.
    var enClair: [String] {
        [capsule.map { Langue.texte("État : \($0)") }, noms.map { Langue.texte("Prestataire : \($0)") }]
            .compactMap { $0 }
    }
}
