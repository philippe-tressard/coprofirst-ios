// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Ce qu'une page à onglets déclare au cadre : son identifiant du site, la table de
/// ses onglets, leurs descriptifs (générés) et la phrase qui dit à qui elle est réservée.
struct PageAOnglets {
    /// L'identifiant de la page du site (`pages.ts`) : `espace-cs`, `admin`.
    let id: String
    /// L'identifiant d'un onglet du site → sa vue, une ligne par onglet.
    let ecrans: [String: any OngletDePage.Type]
    let descriptifs: [String: String]
    let reserve: String
    /// La page dont l'app ne porte qu'une partie (le Paramétrage, #16) : sa barre n'offre
    /// que les onglets inscrits, puis « Sur le site », qui renvoie à chacun des autres par
    /// son adresse du site (`routes`, générées). Sans elles, un onglet non inscrit dit
    /// « Bientôt ».
    var routes: [String: String]?
    /// Le titre de l'écran : le libellé du menu par défaut — un grand titre ne passe pas
    /// à la ligne, « Espace Conseil Syndical (CS) » se tronquerait.
    var titre: KeyPath<PageDeNavigation, String> = \.libelle
    /// Sous « Sur le site », les chemins d'ici vers un onglet que l'app porte.
    var chemins: [String: CheminVersUnOnglet] = [:]
    /// Les onglets servis AU-DESSUS du plancher, chacun derrière sa porte (#910) : une installation
    /// qui ne la sert pas ne montre pas l'entrée — elle mènerait à une route qu'elle n'a pas. Une porte
    /// s'en retire quand le plancher l'atteint (« Matériel & clés » à v4.82.4, #897).
    var portes: [String: VersionContrat] = [:]

    /// Ceux de `onglets` que cette installation sert : tous, moins ceux dont la porte est fermée.
    func servis(_ onglets: [OngletDuSite], par installation: Installation) -> [OngletDuSite] {
        onglets.filter { portes[$0.id].map(installation.sert) ?? true }
    }
}

/// Le CADRE d'une page à onglets (#15, #16) — titre, barre d'onglets dans l'ordre du
/// site, descriptif de l'onglet, défilement, « tirer pour actualiser » et avis — et
/// l'onglet choisi, que la table de la page inscrit. Écrit une fois : l'Espace CS et le
/// Paramétrage le partagent.
///
/// Une page réservée (`PagesOuvertes`) le redit si on l'atteint autrement que par la
/// barre ; le serveur, lui, refuse chaque route à qui n'a pas le rôle.
struct CadreAOnglets: View {
    let contexte: ContexteDeMenu
    let page: PageAOnglets
    @Environment(Parcours.self) private var parcours
    @Environment(\.palette) private var palette
    @OngletTenu private var tenu: OngletVise
    @State private var avis = AvisDuGeste()
    @State private var actualisation = 0

    init(contexte: ContexteDeMenu, page: PageAOnglets) {
        self.contexte = contexte
        self.page = page
        _tenu = OngletTenu(page: page.id)
    }

    private var droits: DroitsOnglet {
        DroitsOnglet(profil: parcours.ouverteAJour?.profil ?? contexte.installation.profil)
    }

    /// Les onglets que ce compte ouvre, dans l'ordre du site (`OngletsDuSite.ouverts`), et que
    /// l'installation sert (`PageAOnglets.servis`).
    private var ouverts: [OngletDuSite] {
        page.servis(OngletsDuSite.ouverts(page: page.id, droits: droits), par: contexte.installation)
    }

    /// Ceux que l'app ne porte pas, sur une page qui renvoie au site.
    private var ailleurs: [OngletDuSite] {
        page.routes == nil ? [] : ouverts.filter { page.ecrans[$0.id] == nil }
    }

    private var barre: [OngletDuSite] {
        guard page.routes != nil else { return ouverts }
        let portes = ouverts.filter { page.ecrans[$0.id] != nil }
        return ailleurs.isEmpty ? portes : portes + [.surLeSite]
    }

    /// L'onglet que la porte demande sur CETTE page (#750), tant que le cadre ne l'a pas pris :
    /// lu dès le premier rendu, l'onglet d'avant ne se charge pas pour rien.
    private var vise: OngletVise? {
        parcours.porte.ongletVise.flatMap { $0.page == page.id ? $0 : nil }
    }

    /// L'onglet ouvert : celui qu'on demande s'il est dans la barre ; sinon le premier de sa rubrique, ou de la barre
    /// (`Rubrique.repli`).
    static func actif(_ demande: String?, dans barre: [OngletDuSite], page: [OngletDuSite] = []) -> OngletDuSite? {
        barre.first { $0.id == demande } ?? Rubrique.repli(de: demande, dans: barre, page: page)
    }

    var body: some View {
        Group {
            if PagesOuvertes.ouverte(page.id, droits: droits),
                let actif = Self.actif((vise ?? tenu).onglet, dans: barre, page: OngletsDuSite.parPage[page.id] ?? [])
            {
                contenu(actif)
            } else {
                ContentUnavailableView(
                    contexte.page.titre, systemImage: "lock.shield", description: Text(page.reserve))
            }
        }
        .onChange(of: vise, initial: true) { _, demande in
            guard let demande else { return }
            tenu = demande
            parcours.porte.ongletVise = nil
        }
        .fondDePage()
        .navigationTitle(contexte.page[keyPath: page.titre])
        .titreDeMenu()
        .toolbar { PastilleOuSuisJe(installation: contexte.installation, cloche: true) }
    }

    private func contenu(_ actif: OngletDuSite) -> some View {
        ScrollViewReader { defilement in
            page(actif).environment(\.defilementDePage, defilement)
        }
    }

    private func page(_ actif: OngletDuSite) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                barres(actif)
                if let descriptif = page.descriptifs[actif.id] ?? OngletSurLeSite.descriptif(actif) {
                    Text(TexteDuSite.apercu(descriptif))
                        .font(.subheadline)
                        .foregroundStyle(palette.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                ecran(actif)
                    .id(actif.id)
                    .transition(.opacity)
            }
            .padding(.horizontal, Mise.marge)
            .padding(.bottom, 32)
            .largeurDeLecture()
            .animation(.snappy(duration: 0.22), value: actif.id)
        }
        .actualisable { actualisation += 1 }
        .avisEphemere(avis)
        // Un onglet se note comme le site (`trackTabView`) ; « Sur le site » n'en est pas un.
        .pageVue(actif == .surLeSite ? nil : CheminDuSite.onglet(actif.id, de: contexte.page.route))
    }

    /// Les rubriques du site au-dessus des onglets de celle qui est ouverte (#905) — toucher une rubrique ouvre son
    /// premier onglet ; une page sans rubrique, ou qui n'en ouvre qu'une à ce compte, garde sa seule rangée.
    @ViewBuilder
    private func barres(_ actif: OngletDuSite) -> some View {
        let onglet = Binding { actif.id } set: { choisir($0, sous: nil) }
        let rubriques = Rubrique.de(barre)
        if let ouverte = rubriques.first(where: { $0.onglets.contains(actif) }) {
            let rubrique = Binding { ouverte } set: { $0.onglets.first.map { choisir($0.id, sous: nil) } ?? () }
            VStack(alignment: .leading, spacing: 10) {
                BarreSoulignee(
                    elements: rubriques, choisi: rubrique,
                    debord: Mise.marge, libelle: \.nom, identifiant: "rubrique", repere: \.id)
                if ouverte.deplie { BarreOnglets(onglets: ouverte.onglets, actif: onglet) }
            }
            // La rangée d'onglets dit elle-même un onglet choisi ; absente d'un côté, rien ne le dirait.
            .sensoryFeedback(.selection, trigger: ouverte.deplie)
        } else {
            BarreOnglets(onglets: barre, actif: onglet)
        }
    }

    @ViewBuilder
    private func ecran(_ onglet: OngletDuSite) -> some View {
        if onglet == .surLeSite, let routes = page.routes {
            OngletSurLeSite(
                onglets: ailleurs, descriptifs: page.descriptifs, routes: routes,
                adresse: contexte.installation.adresse, chemins: page.chemins
            ) { parcours.suivre($0.vise, auSite: $0.route, dans: contexte.installation) }
        } else if let type = page.ecrans[onglet.id] {
            AnyView(type.init(contexte: contexteOnglet(onglet)))
        } else {
            OngletBientot(onglet: onglet)
        }
    }

    private func contexteOnglet(_ actif: OngletDuSite) -> ContexteOnglet {
        ContexteOnglet(
            installation: contexte.installation, service: parcours.service, droits: droits, avis: avis,
            actualisation: actualisation,
            // Un onglet refusé laisse le premier, sans le sous-onglet demandé.
            sousOnglet: Binding {
                let ouvert = vise ?? tenu
                return ouvert.onglet == actif.id ? ouvert.sous : nil
            } set: { choisir(actif.id, sous: $0) })
    }

    private func choisir(_ onglet: String, sous: String?) {
        tenu = OngletVise(page: page.id, onglet: onglet, sous: sous)
    }
}
