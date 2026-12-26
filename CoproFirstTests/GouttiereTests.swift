// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI
import Testing
import UIKit

@testable import CoproFirst

/// Les mots de la gouttière du carnet tiennent chacun sur UNE ligne, dans les deux langues
/// (#695) : « CONTRAT » se coupait en « CONTRA / T », « UPCOMING » en « UPCOM- / ING ». Mesuré
/// comme `e2e/gouttiere-nature` du site : la police du mot (`caption2`, espacé), à la taille de
/// texte ordinaire, réduite au plus de `Gouttiere.reductionMax` — l'espacement ne se réduit pas.
struct GouttiereTests {
    /// Le mot tient dans la colonne, à la taille par défaut, réduit au plus de `reductionMax` —
    /// la mesure même de `TexteSansCoupure`, qui le dessine.
    private static func tient(_ mot: String, poids: Font.Weight, espacement: CGFloat) -> Bool {
        let lettres = TexteSansCoupure.largeurDe(mot, en: .large, style: .caption2, poids: poids)
        return lettres * Gouttiere.reductionMax + espacement * CGFloat(mot.count) <= Gouttiere.largeurDeBase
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

    /// La date sur une ligne, sur les douze mois (« 28 sept. 26 » est le plus large, #819).
    @Test(arguments: Langue.allCases)
    func laDateDesDouzeMoisTient(langue: Langue) throws {
        for mois in 1...12 {
            let jour = try #require(FormatsDuSite.lire(String(format: "2026-%02d-28", mois)))
            let date = FormatsDuSite.dateCompacte(jour, dans: langue)
            let police = UIFont.monospacedDigitSystemFont(
                ofSize: TexteSansCoupure.points(.large, style: .caption), weight: .regular)
            let largeur = (date as NSString).size(withAttributes: [.font: police]).width
            #expect(largeur * Gouttiere.reductionMax <= Gouttiere.largeurDeBase, "« \(date) » : trop large")
        }
    }

    /// Un dossier se dit « DOSS. », l'abrégé du site — plus « AFF. » (#695) ; « CASE » en anglais.
    @Test func unDossierSeDitDOSS() {
        #expect(Gouttiere.Nature.affaire.abrege(dans: .fr) == "DOSS.")
        #expect(Gouttiere.Nature.affaire.abrege(dans: .en) == "CASE")
    }
}
