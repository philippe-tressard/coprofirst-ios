// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// « Ma résidence » : la Fiche, le Carnet d'entretien et le Règlement — ces deux
/// derniers réservés aux propriétaires et au conseil syndical, comme sur le site.
struct ResidenceView: View {
    let installation: Installation
    let titre: String
    @Environment(Parcours.self) private var parcours
    @Environment(\.dynamicTypeSize) private var taille
    @OngletTenu(page: OngletsResidence.page, defaut: OngletResidence.fiche.rawValue) private var ouvert
    @Environment(\.selectionsDeLaPage) private var selections
    @State private var accesReglement: Bool?
    /// La fiche ouverte (document, affaire, question, syndic) : poussée sur iPhone, à côté
    /// de l'onglet sur iPad (`ListeEtFiche`, #222).
    @State private var choisie: DestinationResidence?
    /// Dans le carnet du pliable (#278), la page ouverte à droite du sommaire.
    @State private var page: PageDeResidence?
    /// Le bandeau ouvert de la Fiche, et ce qu'un lien demande d'y montrer (#936).
    @State private var fiche = EtatDeLaFiche()

    private var onglet: String { ouvert.onglet }
    private var droits: DroitsOnglet { DroitsOnglet(profil: parcours.ouverteAJour?.profil) }
    private var ouverts: [OngletDuSite] { OngletsResidence.ouverts(droits, accesReglement: accesReglement) }

    private var sommaire: [PageDeResidence] { PageDeResidence.sommaire(droits, accesReglement: accesReglement) }

    var body: some View {
        Group {
            if parcours.presentation == .carnet, let service = parcours.service.residence {
                ListeEtFiche(selection: $page, partage: .proportion(0.5), memoire: PageDeResidence.liste) {
                    SommaireResidence(pages: sommaire, choisie: $page)
                } fiche: { page in
                    PageResidence(
                        page: page, installation: installation, service: service, droits: droits, etat: fiche
                    ) { self.page = $0 }
                }
                .barreSousLeTitre { BandeauHorsLigne() }
            } else {
                ListeEtFiche(selection: $choisie, memoire: "residence") {
                    onglets
                } fiche: { destination in
                    destination.ecran(installation)
                }
                .barreSousLeTitre {
                    VStack(spacing: 0) {
                        BandeauHorsLigne()
                        if ouverts.count > 1 { choixOnglet }
                    }
                }
            }
        }
        .navigationTitle(titre)
        .titreDeMenu()
        .toolbar { PastilleOuSuisJe(installation: installation, cloche: true) }
        .ongletDemande(OngletsResidence.page) { demande in
            guard ouverts.contains(where: { $0.id == demande.onglet }) else { return }
            ouvert.choisi = demande.onglet
            if let cible = CibleDeLaFiche(ancre: demande.sous) { viser(cible) }
            page = PageDeResidence.ouverte(sous: demande.onglet, depuis: page) ?? sommaire.first
        }
        // Un autre onglet : la fiche d'à côté n'est plus la sienne.
        .onChange(of: onglet) { choisie = nil }
        .onChange(of: ouverts, initial: true) { _, ouverts in
            // Un onglet qui se ferme (rôle, accès retiré) ramène sur la Fiche — `BarreOnglets`.
            if !ouverts.contains(where: { $0.id == onglet }) { ouvert.choisi = OngletResidence.fiche.rawValue }
        }
        // Déplié ou plié, la même page (#865) : le sommaire suit l'onglet, l'onglet suit le sommaire.
        .onChange(of: page) { _, page in
            if let page { ouvert.choisi = page.onglet.rawValue }
        }
        .onAppear {
            fiche.cible = fiche.cible ?? selections?.cible
            guard parcours.presentation != .carnet, fiche.cible == nil, fiche.ouverte == nil,
                case .rubrique(let rubrique) = selections?.sommaireARouvrir, rubrique.pliable
            else { return }
            // Demandée, pas seulement ouverte : l'appareil replié, son bandeau resterait sous l'écran.
            fiche.cible = .rubrique(rubrique)
        }
        .onChange(of: onglet) { noterLaPage() }
        .onChange(of: fiche.ouverte) { noterLaPage() }
        .onChange(of: fiche.cible) { _, cible in selections?.noter(cible: cible) }
        .task {
            await parcours.rafraichirProfil()
            guard droits.proprioOuCS, let service = parcours.service.residence else { return }
            // Une réponse en échec ne masque rien : l'onglet ouvert dira l'erreur.
            accesReglement = (try? await service.accesReglement(installation)) ?? true
        }
    }

    /// Hors du carnet du pliable, la page qu'il rouvrirait : l'onglet, et le bandeau ouvert de la Fiche.
    private func noterLaPage() {
        guard parcours.presentation != .carnet, let selections else { return }
        let bandeau = fiche.ouverte.map(PageDeResidence.rubrique)
        selections.memoire.noter(
            PageDeResidence.ouverte(sous: onglet, depuis: bandeau), sous: selections.cle(PageDeResidence.liste))
    }

    /// Un lien, ou « Voir le règlement dans la Fiche » : la Fiche ouvre la rubrique qui porte ce qu'on demande.
    private func viser(_ cible: CibleDeLaFiche) {
        // Une fiche poussée par-dessus le cacherait.
        choisie = nil
        ouvert.choisi = OngletResidence.fiche.rawValue
        fiche.cible = cible
        selections?.noter(cible: cible)
    }

    /// L'onglet ouvert : la liste de `ListeEtFiche`.
    private var onglets: some View {
        Group {
            if let service = parcours.service.residence {
                switch OngletResidence(rawValue: onglet) ?? .fiche {
                case .fiche:
                    FicheView(installation: installation, service: service, droits: droits, etat: fiche)
                case .carnet: CarnetView(installation: installation, service: service, droits: droits)
                case .reglement:
                    ReglementView(installation: installation, service: service, cs: droits.cs) {
                        viser(.rubrique(.reglement))
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .fondDePage()
    }

    /// Les onglets : un segment, qui devient un menu aux très grandes tailles de texte
    /// (« Carnet d'entretien » ne tiendrait plus dans un tiers de largeur).
    @ViewBuilder
    private var choixOnglet: some View {
        let choix = Picker("Onglet", selection: $ouvert.choisi) {
            ForEach(ouverts) { Text($0.libelle).tag($0.id) }
        }
        Group {
            if taille.isAccessibilitySize {
                choix.pickerStyle(.menu).frame(maxWidth: .infinity, alignment: .leading)
            } else {
                choix.pickerStyle(.segmented)
            }
        }
        .padding(.horizontal, Mise.marge)
        .padding(.vertical, 8)
        .sensoryFeedback(.selection, trigger: onglet)
        .accessibilityIdentifier("residence.onglets")
    }
}

/// Ce qu'un écran de la résidence ouvre — sa fiche, par `LienDeFiche`.
enum DestinationResidence: Hashable {
    case document(DocumentAOuvrir)
    case affaire(Int)
    case question(QuestionReglement)
    /// L'annuaire, ouvert sur la section du syndic (« Syndic » de la Fiche → ici).
    case syndic

    /// Un document de la résidence, ouvert dans l'aperçu du système.
    static func document(_ document: DocumentResidence) -> Self {
        .document(DocumentAOuvrir(id: document.id, nom: document.fichier, titre: document.titre))
    }

    @MainActor @ViewBuilder
    func ecran(_ installation: Installation) -> some View {
        switch self {
        case .document(let document):
            DocumentView(document, installation: installation)
        case .affaire(let id):
            DetailAffaireView(id: id, installation: installation)
        case .question(let question):
            QuestionReglementView(question: question, installation: installation)
        case .syndic:
            AnnuaireView(installation: installation, titre: TextesAnnuaire.titre, ancre: .syndic)
        }
    }
}

extension ResidenceView: EcranDeMenu {
    init(contexte: ContexteDeMenu) {
        self.init(installation: contexte.installation, titre: contexte.page.titre)
    }
}
