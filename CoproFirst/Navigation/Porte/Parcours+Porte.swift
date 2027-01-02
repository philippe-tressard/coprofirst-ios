// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// LA porte de navigation : un lien (#18) ou une notification (#17) devient une
/// `Destination`, et seul `suivre(_:)` l'ouvre.
///
/// | La résidence du lien | Ce qui se passe |
/// |---|---|
/// | celle qui est ouverte | l'écran, tout de suite |
/// | une résidence connue | sa connexion (Face ID si la session est gardée), puis l'écran |
/// | un hôte jamais vu | un lien : la connexion, adresse pré-remplie — découverte, puis confirmation de l'hôte avant tout mot de passe (#82) ; une notification (`decouvrir: false`) : rien, `false` rendu — l'app ne découvre pas une installation sur une sollicitation |
///
/// Une page que l'app ne porte pas s'ouvre dans Safari, au-dessus de l'app, quelle que
/// soit la résidence : un lien à jeton ne demande pas d'être connecté.
extension Parcours {
    @discardableResult
    func suivre(_ destination: Destination, decouvrir: Bool = true) -> Bool {
        if case .navigateur(let url) = destination.ecran {
            porte.pageWeb = PageWeb(url: url)
            return true
        }
        if let ouverte, ouverte.adresse == destination.adresse {
            montrer(destination.ecran, dans: ouverte)
            return true
        }
        if let connue = connues.liste.first(where: { $0.adresse == destination.adresse }) {
            // Rien d'ouvert ni d'empilé, et l'entrée (`EntreeView`) montre déjà cette
            // résidence : son retour (Face ID) ou sa connexion suffit.
            if ouverte != nil || connues.derniere?.adresse != connue.adresse || !chemin.isEmpty {
                changer(pour: connue)
            }
        } else {
            guard decouvrir else { return false }
            changer(pour: nil)
            chemin = [.connexion(Preremplissage(adresse: destination.adresse, origine: .lien))]
        }
        porte.enAttente = destination.ecran == .connexion ? nil : destination
        return true
    }

    /// Ce qui arrive de DEHORS — notification touchée, lien, montre : l'app va d'abord à l'écran demandé,
    /// la question de la mesure attend l'ouverture ordinaire suivante (#858).
    @discardableResult
    func suivreDeDehors(_ destination: Destination, decouvrir: Bool = true) -> Bool {
        guard suivre(destination, decouvrir: decouvrir) else { return false }
        mesureFermee = destination.adresse
        return true
    }

    /// Appelé à chaque ouverture d'une résidence : l'écran d'un lien qui l'attendait ;
    /// celui d'une autre résidence tombe — l'utilisateur est allé ailleurs.
    func suivreLeLienEnAttente(_ installation: Installation) {
        guard let attente = porte.enAttente else { return }
        porte.enAttente = nil
        if attente.adresse == installation.adresse { montrer(attente.ecran, dans: installation) }
    }

    /// La cloche s'est refermée : l'écran de l'alerte qu'on y a touchée, s'il y en a une (#809).
    func suivreLAlerteTouchee() {
        guard let destination = porte.apresLaCloche else { return }
        porte.apresLaCloche = nil
        suivre(destination, decouvrir: false)
    }

    /// Une résidence peut-elle s'ouvrir d'elle-même (le retour par Face ID, au lancement) ?
    /// Pas sous un lien qui en vise une autre : la connexion du lien est par-dessus, et
    /// c'est elle que l'utilisateur regarde.
    func ouvertureLibre(_ installation: Installation) -> Bool {
        porte.enAttente.map { $0.adresse == installation.adresse } ?? true
    }

    /// Les pages de la barre de cette résidence, pour ce compte, dans leur ordre —
    /// celles qu'affiche `OngletsView`, et celles où la porte peut se poser.
    func pagesDeLaBarre(_ installation: Installation) -> [PageDeNavigation] {
        let profil = ouverteAJour?.profil ?? installation.profil
        return PagesOuvertes.filtrer(installation.pages, droits: DroitsOnglet(profil: profil))
    }

    /// Mène d'un écran à l'ONGLET d'une autre page (#750). Le compte qui n'a pas cette page dans sa
    /// barre (l'administrateur seul et l'Espace CS) la trouve sur le site, qui la lui sert : `route`,
    /// l'adresse générée de l'onglet, s'ouvre dans Safari, au-dessus de l'app.
    func suivre(_ vise: OngletVise, auSite route: String?, dans installation: Installation) {
        var ecran = Destination.Ecran.page(vise.page, onglet: vise.onglet, sous: vise.sous)
        if !pagesDeLaBarre(installation).contains(where: { $0.id == vise.page }),
            let lien = route.flatMap({ OngletSurLeSite.lien($0, sur: installation.adresse) })
        {
            ecran = .navigateur(lien)
        }
        suivre(Destination(adresse: installation.adresse, ecran: ecran), decouvrir: false)
    }

    /// Une page de la résidence reconnue, avant toute connexion : demander l'accès, mot de passe oublié. Dans l'app,
    /// jamais dans le navigateur par défaut, qu'Apple juge inadapté pour créer un compte ou se connecter (#822) ;
    /// la page fermée, la connexion est là, saisie comprise.
    func ouvrirSurLeSite(_ chemin: String) {
        guard let adresse = reconnue?.adresse else { return }
        let page = CheminDuSite.adresse(chemin: chemin, sur: adresse)
        suivre(Destination(adresse: adresse, ecran: .navigateur(page)), decouvrir: false)
    }

    /// Le compte vient d'être lu, ou n'a pas pu l'être : l'écran qui l'attendait s'ouvre, ou se refuse (#926).
    func suivreCeQuiAttendLeCompte() {
        guard let attente = porte.attendLeCompte, let ouverte, attente.adresse == ouverte.adresse else { return }
        montrer(attente.ecran, dans: ouverte, attendre: false)
    }

    /// Une page que ce compte n'a pas (#926). Ses droits gardés manquent, ou datent d'avant un changement de rôle :
    /// il se lit d'abord, et `false` laisse l'écran attendre — sauf hors ligne, où il ne se lira pas.
    private func refuser(_ ecran: Destination.Ecran, dans installation: Installation, attendre: Bool) -> Bool {
        if attendre && consultation == nil && mesureLue != installation.adresse {
            porte.attendLeCompte = Destination(adresse: installation.adresse, ecran: ecran)
            Task { await rafraichirProfil() }
            return false
        }
        // Un compte qu'on n'a jamais lu n'a pas été refusé : rien à en dire.
        if ouverteAJour?.profil != nil { avisDesPortes.dire(ErreurService.introuvable.phrase, ton: .info) }
        return true
    }

    private func montrer(_ ecran: Destination.Ecran, dans installation: Installation, attendre: Bool = true) {
        let pages = pagesDeLaBarre(installation).map(\.id)
        porte.attendLeCompte = nil
        guard !Aiguillage.refuse(ecran, pages: pages) || refuser(ecran, dans: installation, attendre: attendre) else {
            return
        }
        let aiguillage = Aiguillage.aiguiller(ecran, pages: pages, visibles: presentation.visibles)
        // La cloche est une feuille : tout autre écran demandé la referme d'abord.
        clocheOuverte = aiguillage == .cloche
        // L'onglet demandé suit sa page, dans la barre ou dans « Plus » ; une demande d'avant tombe.
        (porte.ongletVise, porte.ficheVisee) = (nil, nil)
        if case .page(let page, let onglet?, let sous, let fiche) = ecran, pages.contains(page) {
            porte.ongletVise = OngletVise(page: page, onglet: onglet, sous: sous)
            porte.ficheVisee = fiche
            // La page qui s'ouvre montre ce qu'on demande, pas la fiche laissée la dernière fois.
            if self.onglet != page && ouverteDansPlus != page { selections.oublier(page: page) }
        }
        switch aiguillage {
        case .onglet(let id):
            onglet = id
            // Une page au-delà de la barre du bas s'ouvre DANS « Plus » ; retenue, elle se
            // retrouve aussi si la barre latérale prend la place (lien reçu au lancement).
            if id == Aiguillage.idPlus, case .page(let page, _, _, _) = ecran { ouverteDansPlus = page }
        case .affaireDansLOnglet(let id, let affaire):
            porte.affaireDansLOnglet = affaire
            onglet = id
        case .affaireEnFeuille(let affaire):
            porte.affaireEnFeuille = AffaireEnFeuille(id: affaire)
        case .elementDuFil(let cle):
            // Sans le fil dans la barre, l'élément n'a pas où s'ouvrir : l'accueil seul.
            aOuvrir = pages.contains(OrdrePages.idFil) ? cle : nil
            onglet = OrdrePages.accueil(pages)
        case .cloche:
            break
        }
    }
}
