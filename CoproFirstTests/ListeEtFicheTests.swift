// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import SwiftUI
import Testing

@testable import CoproFirst

/// La liste et la fiche côte à côte (#222) : la largeur de la liste, en classe régulière.
struct ListeEtFicheTests {
    @Test func uneColonneBorneeTientSaLargeurIdeale() {
        let partage = Partage.parDefaut
        #expect(partage.largeurDeLaListe(dans: 1376) == Mise.listeIdeale, "iPad 13 pouces en paysage")
        #expect(partage.largeurDeLaListe(dans: 1032) == Mise.listeIdeale, "en portrait")
    }

    @Test func laListeNePrendJamaisPlusQueLaMoitie() {
        let partage = Partage.liste(ideale: 400, min: 300, max: 440)
        #expect(partage.largeurDeLaListe(dans: 694) == 347, "Split View aux deux tiers : la fiche reste la plus large")
        #expect(partage.largeurDeLaListe(dans: 500) == 300, "jamais sous la borne basse")
    }

    @Test func leCarnetCoupeAuPli() {
        #expect(Partage.proportion(0.5).largeurDeLaListe(dans: 900) == 450)
        #expect(Partage.proportion(1.4).largeurDeLaListe(dans: 900) == 900, "une part bornée à 1")
        #expect(Partage.proportion(-1).largeurDeLaListe(dans: 900) == 0)
    }

    @Test func laFicheVaOuLaClasseDeTailleLeDit() {
        #expect(Disposition.pour(.compact, colonneFournie: true) == .pile, "iPhone, Split View étroit : la pile")
        #expect(Disposition.pour(nil, colonneFournie: false) == .pile)
        #expect(Disposition.pour(.regular, colonneFournie: true) == .colonne, "iPad : la colonne de la page")
        #expect(Disposition.pour(.regular, colonneFournie: false) == .coteACote, "sans colonne : le repli")
    }

    /// Un résumé du fil (point du conseil, annonce…) suit la fiche dès qu'une page de droite
    /// existe ; en feuille, il couvrait les deux pages du Duo ouvert (#857).
    @Test func unResumeDuFilNEstEnFeuilleQuEnPile() {
        let resume = CibleDuFil.resume(lien: nil)
        #expect(Disposition.pile.enFeuille(resume), "iPhone, iPad en portrait : la feuille")
        #expect(!Disposition.colonne.enFeuille(resume), "carnet, iPad en paysage : la page de droite")
        #expect(!Disposition.coteACote.enFeuille(resume), "le repli côte à côte de même")
        #expect(!Disposition.pile.enFeuille(.affaire(id: 41)), "le reste a toujours son écran")
    }

    /// L'iPad en portrait : deux colonnes, la fiche par-dessus la liste ; en paysage, liste
    /// et fiche côte à côte. Liste, fiche et barre en portrait étaient illisibles.
    @Test func enPortraitLaFicheVaParDessus() {
        #expect(FicheParDessus.enPortrait(CGSize(width: 820, height: 1180)), "iPad 11 pouces en portrait")
        #expect(FicheParDessus.enPortrait(CGSize(width: 1032, height: 1376)), "iPad 13 pouces en portrait")
        #expect(!FicheParDessus.enPortrait(CGSize(width: 1180, height: 820)), "en paysage : rien ne change")
        #expect(!FicheParDessus.enPortrait(.zero), "pas encore mesurée : côte à côte")
        #expect(Disposition.pour(.regular, colonneFournie: true, parDessus: true) == .pile)
        #expect(Disposition.pour(.regular, colonneFournie: false, parDessus: true) == .pile, "ni le repli")
    }

    /// Le clavier d'une feuille retranche sa hauteur des marges sûres : la fenêtre se mesure
    /// marges rendues, sinon l'iPad en portrait passait pour un paysage et la fiche poussée
    /// disparaissait à la saisie.
    @Test func leClavierNeFaitPasBasculerLaPage() {
        let avecClavier = FicheParDessus.fenetre(
            CGSize(width: 1032, height: 900), marges: EdgeInsets(top: 24, leading: 0, bottom: 452, trailing: 0))
        #expect(avecClavier == CGSize(width: 1032, height: 1376))
        #expect(FicheParDessus.enPortrait(avecClavier), "toujours le portrait")
    }

    /// Le titre d'un menu se règle par UN modificateur, la colonne ouverte ou non (#279) :
    /// un `if` donnait deux identités à la page, qui bouclait en s'ouvrant.
    @MainActor @Test func leTitreDeMenuSuitLaColonneEtLaTaille() {
        #expect(TitreDeMenu.mode(barreSurLaFiche: true, taille: .large) == .enTete, "une fiche à côté")
        #expect(TitreDeMenu.mode(barreSurLaFiche: true, taille: .accessibility3) == .enTete)
        #expect(TitreDeMenu.mode(barreSurLaFiche: false, taille: .large) == .grand)
        #expect(TitreDeMenu.mode(barreSurLaFiche: false, taille: .accessibility3) == .enLigne, "le très grand texte")
    }

    /// Au carnet du pliable ouvert, la page a sa barre à elle : une fiche ouverte à côté ne
    /// pose pas son titre en tête, où il partageait sa rangée avec la pastille (#694).
    @MainActor @Test func auCarnetLeTitreGardeSaLigneLaFicheOuverte() {
        let carnet = ColonneDeFiche(barreCommune: false)
        let ipad = ColonneDeFiche()
        let jeton = UUID()
        carnet.ouvrir(par: jeton, partage: .proportion(0.5))
        ipad.ouvrir(par: jeton, partage: .parDefaut)
        #expect(!carnet.barreSurLaFiche && ipad.barreSurLaFiche)
        #expect(TitreDeMenu.mode(barreSurLaFiche: carnet.barreSurLaFiche, taille: .large) == .grand)
        #expect(TitreDeMenu.mode(barreSurLaFiche: ipad.barreSurLaFiche, taille: .large) == .enTete)
    }

    /// Le titre en tête, l'action de la page passe à droite : iOS 26 retire la gauche (#223).
    @MainActor @Test func lActionDeMenuPasseADroiteQuandLeTitreEstEnTete() {
        #expect(TitreDeMenu.actionADroite(barreSurLaFiche: true, taille: .large), "une fiche à côté")
        #expect(!TitreDeMenu.actionADroite(barreSurLaFiche: false, taille: .large))
        #expect(!TitreDeMenu.actionADroite(barreSurLaFiche: false, taille: .accessibility3))
    }

    /// Une liste qui disparaît après l'apparition de la suivante ne ferme pas la colonne
    /// de celle-ci (Liste → Archives, un onglet qui change).
    @MainActor @Test func uneSeuleListeOccupeLaColonne() {
        let colonne = ColonneDeFiche()
        let premiere = UUID()
        let seconde = UUID()
        colonne.ouvrir(par: premiere, partage: .parDefaut)
        colonne.ouvrir(par: seconde, partage: .proportion(0.5))
        colonne.fermer(par: premiere)
        #expect(colonne.ouverte, "la seconde l'occupe toujours")
        #expect(colonne.partage == .proportion(0.5))
        colonne.montrer(.init(id: 1, vue: AnyView(EmptyView())), par: premiere)
        #expect(colonne.contenu == nil, "l'ancienne n'y montre plus rien")
        colonne.montrer(.init(id: 2, vue: AnyView(EmptyView())), par: seconde)
        #expect(colonne.contenu?.id == AnyHashable(2))
        colonne.fermer(par: seconde)
        #expect(!colonne.ouverte && colonne.contenu == nil, "fermée : la page reprend la largeur")
    }

    @Test func laColonneParDefautResteDansSesBornes() {
        #expect(Mise.listeMin <= Mise.listeIdeale && Mise.listeIdeale <= Mise.listeMax)
    }
}
