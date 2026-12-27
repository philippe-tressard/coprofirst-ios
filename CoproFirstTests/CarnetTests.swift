// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI
import Testing

@testable import CoproFirst

#if compiler(>=6.4)
import UIKit
#endif

// Le carnet de l'iPhone pliable ouvert (#119) : une présentation de plus de la navigation,
// choisie sur la classe de taille ET la charnière, jamais sur l'appareil.

private let pages = ["tableau-de-bord", "residence", "mes-demandes", "mon-lot", "annuaire", "faq", "communaute"]
private typealias Place = PresentationNavigation.Place

struct CarnetTests {
    @Test func laCharniereOuverteFaitLeCarnetEnClasseReguliereSeulement() {
        #expect(PresentationNavigation.pour(.regular, posture: .deplie) == .carnet)
        #expect(PresentationNavigation.pour(.regular, posture: .entrouvert) == .carnet, "ouvert comme un livre")
        #expect(PresentationNavigation.pour(.regular, posture: .sansPli) == .barreLaterale, "l'iPad")
        #expect(PresentationNavigation.pour(.regular, posture: .plie) == .barreLaterale)
        #expect(
            PresentationNavigation.pour(.compact, posture: .deplie) == .barreDuBas,
            "déplié mais étroit (Split View) : la barre du bas, qui tient partout")
        #expect(PresentationNavigation.pour(nil, posture: .deplie) == .barreDuBas)
        #expect(PresentationNavigation.pour(.regular) == .barreLaterale, "sans posture lue : pas de carnet")
    }

    @Test func leCarnetMontreToutesLesPagesSansPlus() {
        #expect(PresentationNavigation.carnet.visibles == .max)
        let toutes = PagesParDefaut.toutes.map(\.id)
        for id in toutes {
            #expect(
                Aiguillage.aiguiller(.page(id), pages: toutes, visibles: PresentationNavigation.carnet.visibles)
                    == .onglet(id), "\(id) : son intercalaire, jamais « Plus »")
        }
    }

    @Test func deplierPuisReplierRendLaMemePage() {
        for onglet in pages + EntreeFixe.allCases.map(\.rawValue) {
            let carnet = PresentationNavigation.traduire(Place(onglet: onglet), vers: .carnet, pages: pages)
            #expect(carnet == Place(onglet: onglet), "déplié : \(onglet) reste ouverte")
            let plie = PresentationNavigation.traduire(carnet, vers: .barreDuBas, pages: pages)
            let rouvert = PresentationNavigation.traduire(plie, vers: .carnet, pages: pages)
            #expect(rouvert == Place(onglet: onglet), "replié puis rouvert : \(onglet)")
        }
        let dansPlus = Place(onglet: Aiguillage.idPlus, dansPlus: "faq")
        #expect(
            PresentationNavigation.traduire(dansPlus, vers: .carnet, pages: pages) == Place(onglet: "faq"),
            "ouverte dans « Plus » : son intercalaire")
        #expect(
            PresentationNavigation.traduire(Place(onglet: Aiguillage.idPlus), vers: .carnet, pages: pages)
                == Place(onglet: "annuaire"), "« Plus » seul : la première page qu'il portait")
    }

    /// À la taille par défaut, chaque libellé de page tient sur la tranche sans rapetisser ni
    /// se couper : « Communau-té » s'y lisait à 76 pt (capture du 17/11/2026).
    @Test func lesLibellesParDefautTiennentEntiersSurLaTranche() {
        let place = Mise.tranche - 2 * Intercalaires.retrait
        let libelles = PagesParDefaut.toutes.map(\.libelle) + EntreeFixe.allCases.map(\.libelle)
        for libelle in libelles {
            let mot = TexteSansCoupure.plusLongMot(libelle)
            #expect(
                TexteSansCoupure.largeurDe(mot, en: .large, style: .caption2) <= place,
                "« \(mot) » (\(libelle)) dépasse la tranche à la taille par défaut")
        }
        #expect(
            TexteSansCoupure.taille(
                pour: "Administration-générale", dans: place, depuis: .large, plancher: .xSmall, style: .caption2)
                < .large, "un nom renommé trop long descend sous la taille par défaut plutôt que de se couper")
    }

    /// La bande de l'heure (#852), aux mesures de l'iPhone Duo ouvert (iOS 27.2, 27/12/2026).
    @Test func laTrancheSePoseSousLHeureQuandIOSLuiReserveUneBande() {
        let camera = CGRect(x: 215.7, y: 611, width: 58, height: 37)
        let heure = CGRect(x: 867, y: 0, width: 84, height: 124)
        func bande(_ droite: CGFloat, haut: CGFloat = 0, bas: CGFloat = 34, _ zones: CGRect...) -> BandeDeLHeure? {
            BandeDeLHeure(
                marges: EdgeInsets(top: haut, leading: 0, bottom: bas, trailing: droite),
                ecran: EcranMasque(taille: CGSize(width: 951, height: 669), zones: zones))
        }
        #expect(bande(84, camera, heure)?.largeur == 84)
        #expect(bande(84, camera, heure)?.sousLHeure == 124)
        #expect(bande(84, haut: 24, heure)?.sousLHeure == 100, "compté depuis la zone sûre, pas depuis l'écran")
        #expect(bande(84, heure)?.hauteur == 535, "de l'heure au coin arrondi")
        #expect(bande(84, bas: 265, heure) == bande(84, heure), "le clavier ne change rien au menu")

        #expect(bande(0, heure) == nil, "aucune marge à droite : l'iPad, le portrait")
        #expect(bande(84) == nil, "iOS ne dit rien de masqué (avant 27.1) : la tranche d'avant")
        #expect(bande(84, camera) == nil, "la caméra n'est pas dans la bande")
        #expect(
            bande(84, CGRect(x: 807, y: 0, width: 144, height: 82)) == nil,
            "en pleine rotation : l'heure de l'autre sens, plus large que la bande")
        #expect(bande(20, CGRect(x: 931, y: 0, width: 20, height: 124)) == nil, "trop étroite pour un doigt")
        #expect(
            bande(84, CGRect(x: 867, y: 0, width: 84, height: 500)) == nil, "trop peu de place sous l'heure")
    }

    @Test func seulsLOuvertEtLEntrouvertSontOuverts() {
        #expect(Posture.deplie.ouverte)
        #expect(Posture.entrouvert.ouverte)
        #expect(!Posture.plie.ouverte)
        #expect(!Posture.sansPli.ouverte)
    }

    @Test func laPostureSeFixeEnDebugSousLApiSimuleeSeulement() {
        #expect(LancementSimule.posture(["-api-simulee", "-posture", "deplie"]) == .deplie)
        #expect(LancementSimule.posture(["-api-simulee", "-posture", "entrouvert"]) == .entrouvert)
        #expect(LancementSimule.posture(["-api-simulee", "-posture", "plie"]) == .plie)
        #expect(
            LancementSimule.posture(["-api-simulee", "-posture", "ouvert"]) == nil, "valeur inconnue : rien de fixé")
        #expect(
            LancementSimule.posture(["-posture", "deplie"]) == nil, "hors de l'API simulée : la vraie charnière")
    }

    #if compiler(>=6.4)
    /// Au poste seulement (Xcode 27) : la CI n'a pas `UIHinge`.
    @available(iOS 27.1, *)
    @Test func lEtatDeLaCharniereDevientLaPosture() {
        #expect(Posture(UIHinge.Status.closed) == .plie)
        #expect(Posture(UIHinge.Status.partiallyOpen) == .entrouvert)
        #expect(Posture(UIHinge.Status.fullyOpen) == .deplie)
        #expect(Posture(UIHinge.Status.unknown) == .sansPli)
        #expect(Posture(nil) == .sansPli, "sans charnière : ni iPad ni iPhone n'ouvrent le carnet")
    }
    #endif
}
