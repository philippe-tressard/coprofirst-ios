// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Ce que la diffusion du Fil accepte de l'extérieur, pour les captures et les tests au
/// simulateur (Debug : `LancementTVSimule`) ; rien en Release.
struct ReglagesDuHall: Equatable {
    /// La grille immobile (`-sans-cadence`) : aucun cran du carrousel, pour la mesurer.
    var sansCadence = false
    /// Le mouvement réduit, en plus du réglage du système (`-mouvement-reduit`).
    var mouvementReduit = false
    /// Une taille de texte imposée (`-grand-texte`) : la plus grande que tient la grille.
    var grandTexte = false
    /// Une tuile ouverte dès le lancement (`-ouvrir <tuile>`), pour les captures de la lecture.
    var ouverte: String?
    /// Le menu choisi au lancement (`-onglet alertes|fil|communaute|reglages`), pour les captures.
    var onglet: NavigationTV.Onglet?
    /// L'attente avant le retour à l'Accueil (`-inactivite <secondes>`) : les tests la raccourcissent.
    var inactivite = RythmeTV.inactivite
}

extension EnvironmentValues {
    @Entry var reglagesDuHall = ReglagesDuHall()
}

/// La TV du compte (#429, #443), maniée à la télécommande (#582) : la barre des menus de tvOS
/// en haut — Accueil, Alertes, Fil, Communauté, Réglages —, le Fil en tuiles à l'Accueil, chaque
/// zone en entier dans son menu, et la tuile ouverte d'un clic, en plein écran. Deux minutes sans
/// geste : retour à l'Accueil (`NavigationTV`).
struct DiffusionDuFilView: View {
    @State private var diffusion: DiffusionDuFil
    @State private var navigation = NavigationTV()
    let audience: MesureAudience<MemoireEcran.Appairage>
    let retire: () -> Void
    @Environment(\.accessibilityReduceMotion) private var mouvementReduitDuSysteme
    @Environment(\.reglagesDuHall) private var reglages

    init(
        appairage: MemoireEcran.Appairage, service: any ServiceFilDuHall, reglages: ReglagesDuHall,
        audience: MesureAudience<MemoireEcran.Appairage>, retire: @escaping () -> Void
    ) {
        _diffusion = State(
            initialValue: DiffusionDuFil(
                residence: appairage.residence, jeton: appairage.jeton, service: service,
                sansCadence: reglages.sansCadence))
        self.audience = audience
        self.retire = retire
    }

    private var reduit: Bool { mouvementReduitDuSysteme || reglages.mouvementReduit }

    var body: some View {
        @Bindable var navigation = navigation
        TabView(selection: $navigation.onglet) {
            AccueilTVView(diffusion: diffusion, navigation: navigation, reduit: reduit)
                .menu(.accueil, EcranDeHall.accueil, vu: CheminDuSite.fil, audience)
            MenuAlertesView(diffusion: diffusion, navigation: navigation)
                .menu(.alertes, EcranDeHall.alertes, vu: CheminDuSite.notifications, audience)
            MenuFilView(diffusion: diffusion, navigation: navigation)
                .menu(.fil, EcranDeHall.fil, vu: CheminDuSite.fil, audience)
            MenuCommunauteView(diffusion: diffusion, navigation: navigation)
                .menu(.communaute, EcranDeHall.communaute, vu: CheminDuSite.page(CheminDuSite.pageCommunaute), audience)
            ReglagesTVView(residence: diffusion.residence.nom, retire: retire)
                .tabItem { Text(EcranDeHall.reglages) }
                .tag(NavigationTV.Onglet.reglages)
        }
        // Sur fond clair quel que soit le thème de l'Apple TV, comme le panneau de la résidence.
        .environment(\.colorScheme, .light)
        .modifier(GrandTexteImpose(actif: reglages.grandTexte))
        .fullScreenCover(item: tuileOuverte) { tuile in
            LectureDeTuileView(
                tuile: tuile, diffusion: diffusion, reduit: reduit, geste: navigation.geste,
                lectureEnCours: { navigation.lectureEnCours = $0 })
                .environment(\.colorScheme, .light)
                .modifier(GrandTexteImpose(actif: reglages.grandTexte))
        }
        .gestesDuHall(retiree: diffusion.retire, retire: retire)
        .onChange(of: navigation.carrouselRetenu, initial: true) { _, retenu in diffusion.carrouselRetenu = retenu }
        .task { await diffusion.diffuser() }
        .task(id: navigation.gestes) {
            do { try await Task.sleep(for: reglages.inactivite) } catch { return }
            navigation.inactif()
        }
        .task(id: diffusion.lue) { ouvrirAuLancement() }
        .onAppear { if let onglet = reglages.onglet { navigation.onglet = onglet } }
    }

    /// La tuile ouverte, que Retour referme (la présentation plein écran le fait d'elle-même).
    private var tuileOuverte: Binding<TuileDuHall?> {
        Binding { navigation.tuileOuverte } set: { if $0 == nil { navigation.fermer() } }
    }

    /// `-ouvrir <tuile>` (Debug) : la lecture d'une tuile dès que le Fil est lu.
    private func ouvrirAuLancement() {
        guard let id = reglages.ouverte, diffusion.lue else { return }
        let grille = diffusion.grille
        let tuiles = grille.haut + grille.milieu + grille.reste.map(TuileDuHall.carte)
            + diffusion.fil.cloche.map(TuileDuHall.alerte)
        if let tuile = tuiles.first(where: { $0.id == id }) {
            navigation.ouvrir(tuile)
        }
    }
}

private extension View {
    /// Un menu de la barre : son libellé, sa place, et sa page vue sous le chemin de son
    /// équivalent du site (#456) — une par visite du menu.
    func menu(
        _ onglet: NavigationTV.Onglet, _ libelle: String, vu chemin: String?,
        _ audience: MesureAudience<MemoireEcran.Appairage>
    ) -> some View {
        tabItem { Text(libelle) }
            .tag(onglet)
            .pageVueDeLAppareil(chemin, mesure: audience)
    }
}

/// Le grand texte des captures (`-grand-texte`) ; sinon, la taille que règle l'Apple TV.
struct GrandTexteImpose: ViewModifier {
    let actif: Bool

    func body(content: Content) -> some View {
        if actif { content.dynamicTypeSize(.xxxLarge) } else { content }
    }
}
