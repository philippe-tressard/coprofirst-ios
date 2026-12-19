// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Testing
import UIKit

@testable import CoproFirst

/// Les mots de la gouttière du carnet tiennent chacun sur UNE ligne, dans les deux langues
/// (#695) : « CONTRAT » se coupait en « CONTRA / T », « UPCOMING » en « UPCOM- / ING ». Mesuré
/// comme `e2e/gouttiere-nature` du site : la police du mot (`caption2`, espacé), à la taille de
/// texte ordinaire, réduite au plus de `Gouttiere.reductionMax` — l'espacement ne se réduit pas.
struct GouttiereTests {
    private static func tient(_ mot: String, poids: UIFont.Weight, espacement: CGFloat) -> Bool {
        let taille = UIFont.preferredFont(
            forTextStyle: .caption2, compatibleWith: UITraitCollection(preferredContentSizeCategory: .large)
        ).pointSize
        let police = UIFont.systemFont(ofSize: taille, weight: poids)
        let lettres = (mot as NSString).size(withAttributes: [.font: police]).width
        let espaces = espacement * CGFloat(mot.count)
        return lettres * Gouttiere.reductionMax + espaces <= Gouttiere.largeurDeBase
    }

    @Test(arguments: Langue.allCases)
    func chaqueAbregeTientSurUneLigne(langue: Langue) {
        for nature in Gouttiere.Nature.allCases {
            let abrege = nature.abrege(dans: langue)
            #expect(
                Self.tient(abrege, poids: .semibold, espacement: Gouttiere.espacementAbrege),
                "« \(abrege) » (\(langue.rawValue)) : trop large pour la colonne")
        }
    }

    /// « À venir » d'un contrat pas encore commencé : chaque mot sur sa ligne au pire.
    @Test(arguments: Langue.allCases)
    func chaqueMotDeLaMentionTient(langue: Langue) {
        for mot in TextesCarnet.aVenir(dans: langue).uppercased().split(separator: " ") {
            #expect(
                Self.tient(String(mot), poids: .bold, espacement: Gouttiere.espacementMention),
                "« \(mot) » (\(langue.rawValue)) : trop large pour la colonne")
        }
    }

    /// Un dossier se dit « DOSS. », l'abrégé du site — plus « AFF. » (#695) ; « CASE » en anglais.
    @Test func unDossierSeDitDOSS() {
        #expect(Gouttiere.Nature.affaire.abrege(dans: .fr) == "DOSS.")
        #expect(Gouttiere.Nature.affaire.abrege(dans: .en) == "CASE")
    }
}
