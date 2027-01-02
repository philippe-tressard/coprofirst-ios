// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Observation
import SwiftUI

/// Où en est l'utilisateur, d'une seule source lue par la racine :
/// la pile d'entrée (accueil, en savoir plus, connexion, démo), la résidence
/// reconnue (dont la palette s'applique aussitôt), puis la résidence ouverte.
@MainActor @Observable
final class Parcours {
    enum Etape: Hashable {
        case enSavoirPlus
        case connexion(Preremplissage)
        case demo
    }

    /// Ce que la connexion reçoit déjà rempli (démo, résidence connue).
    struct Preremplissage: Hashable {
        var installation: Installation?
        var email = ""
        var aide: String?
        /// L'utilisateur a choisi le mot de passe (ou la session n'est plus gardée) :
        /// la connexion ne redemande pas Face ID pour cette résidence.
        var parMotDePasse = false
        /// L'adresse d'une résidence jamais vue, venue d'un lien (#18) : pré-remplie,
        /// pas encore découverte.
        var adresse: URL?
        /// D'où vient `adresse` : `.lien` (#18) se confirme toujours avant le premier
        /// mot de passe, comme un scan (`GardeHote`, #82).
        var origine: OrigineAdresse = .saisie
    }

    var chemin: [Etape] = [] {
        // Revenu de la connexion où l'a mené un lien : l'utilisateur l'abandonne.
        didSet { if chemin.isEmpty, ouverte == nil { porte.enAttente = nil } }
    }
    /// La résidence dont l'adresse vient d'être reconnue : sa palette colore l'écran.
    var reconnue: Installation?
    private(set) var ouverte: Installation? {
        // Sortir de la résidence, par quelque chemin que ce soit, sort de la consultation.
        didSet { if ouverte == nil { (consultation, porte.attendLeCompte) = (nil, nil) } }
    }
    /// La résidence est ouverte SANS réseau, sur sa dernière lecture gardée (#101) :
    /// on consulte, on n'agit pas (`Session/LectureGardee/Consultation.swift`).
    var consultation: ConsultationHorsLigne?
    @ObservationIgnored var repriseEnCours = false
    /// La feuille « Ouvrir avec Face ID ? », proposée une fois après la 1ʳᵉ connexion.
    var proposerFaceID = false
    var changerDeResidence = false
    /// Un élément du fil à ouvrir dès l'arrivée (argument `-ouvrir` des captures, ou la
    /// porte d'une notification, `Destination.Ecran.element`).
    var aOuvrir: String? {
        didSet {
            #if DEBUG
            if aOuvrir != oldValue {
                let demande = aOuvrir.map { "posée : \($0)" } ?? "effacée"  // langue : journal de débogage
                JournalDuFil.commun.noter("demande \(demande)")
            }
            #endif
        }
    }
    /// L'onglet affiché dans l'espace de la résidence (identifiant de page).
    var onglet = OrdrePages.idFil {
        didSet { noterLeMarquePage() }
    }
    /// La charnière de l'appareil, tenue par `RacineView` (#119) : elle fait le carnet, et
    /// seule elle autorise le marque-page sur disque (`MarquePage.swift`).
    var posture = Posture.sansPli
    /// La présentation de la navigation, tenue de la classe de taille par `RacineView` :
    /// la porte d'un lien s'y règle avant même que l'espace de la résidence s'affiche (#221).
    private(set) var presentation = PresentationNavigation.barreDuBas
    /// La page ouverte dans « Plus » (barre du bas) — celle que la barre latérale reprend.
    var ouverteDansPlus: String? {
        didSet { noterLeMarquePage() }
    }
    /// Ce que la porte d'un lien ou d'une notification retient (`Parcours+Porte`).
    var porte = EtatPorte()
    /// Ce que l'écran de connexion doit dire en arrivant (déconnexion hors ligne…).
    var avis: String?
    /// L'invitation à mettre l'app à jour fermée (#890) : en mémoire seule, elle revient au lancement suivant.
    var miseAJourEcartee = false
    /// La feuille des notifications (la cloche), une seule pour tout l'espace ouvert.
    var clocheOuverte = false
    /// La résidence dont la question de la mesure a été écartée — fermée sans réponse, ou ouverte par ce qui
    /// vient de dehors : elle revient à l'ouverture suivante, comme au site (#858). Rien n'en est gardé.
    var mesureFermee: URL?
    /// La résidence dont le compte a été LU depuis son ouverture : la question ne se pose jamais sur une valeur
    /// gardée d'avant (#858), et un écran réservé ne se refuse pas dessus (`attendLeCompte`, #926).
    var mesureLue: URL?
    /// La résidence dont la revue des moyens d'entrer attend une réponse (#868) : posée à la connexion
    /// fraîche seulement, jamais à la reprise d'une session gardée.
    var moyensARevoir: URL?
    /// La phrase qui suit le geste d'une porte, dite une fois la résidence ouverte.
    @ObservationIgnored let avisDesPortes = AvisDuGeste()
    /// Ce qui suit l'ouverture et la fermeture d'une résidence : les notifications push
    /// (#17), la liaison avec l'Apple Watch (#226). Aucun dans les aperçus.
    @ObservationIgnored var abonnes = AbonnesSession()
    /// La mesure d'audience (coprofirst#2726) : les écrans vus partent à la résidence
    /// ouverte, avec le canal de l'app (`Session/Audience/`).
    @ObservationIgnored let audience: MesureAudience<Installation>
    let service: any ServiceCoproFirst
    let connues: InstallationsConnues
    /// Le seul chemin du mot de passe : la confirmation d'un hôte jamais vu (#82).
    let garde: GardeHote
    /// Le marque-page du pliable, par résidence (#119).
    @ObservationIgnored let marques: MarquesPages
    /// L'élément ouvert de chaque liste nommée de la résidence ouverte (`ListeEtFiche`).
    @ObservationIgnored let selections = MemoireDesSelections()
    /// Ce qu'on a écrit dans une page sans l'envoyer (#863), pour la résidence ouverte.
    @ObservationIgnored let brouillons = MemoireDesBrouillons()

    init(service: any ServiceCoproFirst, connues: InstallationsConnues, marques: MarquesPages = .standard) {
        self.service = service
        self.connues = connues
        self.marques = marques
        garde = GardeHote(service: service, connues: { connues.liste })
        audience = MesureAudience(service: service.serviceAudience, appareil: .deCetAppareil)
        // Au retour, la palette de la dernière résidence s'applique dès le 1er écran.
        reconnue = connues.derniere
        // En consultation hors ligne, rien ne se note : rien ne partirait.
        audience.courante = { [weak self] in self?.consultation == nil ? self?.ouverteAJour : nil }
        ecouterLesSessionsRefusees()
        selections.disque = disqueDesSelections
    }

    /// La palette en vigueur : celle de la résidence ouverte ou reconnue, sinon la charte.
    var palette: Palette { (ouverte ?? reconnue)?.palette ?? .seine }

    func ouvrir(
        _ installation: Installation, premiereConnexion: Bool = false, consultation: ConsultationHorsLigne? = nil
    ) {
        connues.retenir(installation)
        reconnue = installation
        ouverte = installation
        self.consultation = consultation
        // Chaque ouverture repart à neuf pour la question de la mesure (#858) : le compte se relit (hors ligne
        // puis réseau revenu compris). Elle reste écartée si ce qui vient de dehors attend d'être montré.
        mesureLue = nil
        moyensARevoir = nil
        if porte.enAttente?.adresse != installation.adresse && porte.pageWeb == nil { mesureFermee = nil }
        // Rien des listes d'une autre résidence ; le Fil, sauf sur un pliable qui garde un
        // marque-page de celle-ci (#119).
        selections.oublier()
        brouillons.oublier()
        let place = pageARouvrir(installation)
        onglet = place.onglet
        ouverteDansPlus = place.dansPlus
        avis = nil
        chemin = []
        clocheOuverte = false
        // Sans réseau, les abonnés seront prévenus à la reprise de la session.
        if consultation == nil { Task { [abonnes] in await abonnes.ouverte(installation) } }
        if consultation == nil { Task { await relireLaConfiguration(installation) } }
        if premiereConnexion, !connues.faceIDProposee(installation) {
            connues.noterFaceIDProposee(installation)
            proposerFaceID = true
        }
        suivreLeLienEnAttente(installation)
    }

    /// Une connexion fraîche (#405) : le compte se lit (GET /auth/me) AVANT que la résidence
    /// s'ouvre. Un mot de passe temporaire mène droit à sa porte, sans le Fil refusé avant
    /// elle ; la barre est celle du compte dès l'arrivée. L'écran de connexion reste pendant
    /// la lecture, son bouton en attente. Un échec n'empêche rien : la résidence s'ouvre,
    /// et `OngletsView` relit le compte.
    func ouvrirApresLeCompte(_ installation: Installation) async {
        let profil = try? await service.profil(installation)
        if let profil {
            connues.retenir(installation)
            connues.noter(profil, pour: installation)
        }
        ouvrir(installation, premiereConnexion: true)
        // Lu à l'instant : la question n'attend pas la relecture.
        if profil != nil { mesureLue = installation.adresse }
        if profil?.moyensARevoir == true { moyensARevoir = installation.adresse }
    }

    /// Change de présentation (rotation, Split View, pliage) en gardant la page ouverte
    /// (`PresentationNavigation.traduire`).
    func presenter(_ nouvelle: PresentationNavigation) {
        guard nouvelle != presentation else { return }
        if let ouverte {
            let pages = pagesDeLaBarre(ouverte).map(\.id)
            let place = PresentationNavigation.traduire(
                .init(onglet: onglet, dansPlus: ouverteDansPlus), vers: nouvelle, pages: pages)
            onglet = place.onglet
            ouverteDansPlus = place.dansPlus
        }
        presentation = nouvelle
        #if DEBUG
        JournalDuFil.commun.noter("présentation : \(nouvelle)")  // langue : journal de débogage
        #endif
    }

    /// Changer de résidence : retour à la connexion, adresse pré-remplie ou vide.
    func changer(pour installation: Installation?) {
        Task { [audience] in await audience.vider() }
        changerDeResidence = false
        ouverte = nil
        reconnue = installation
        chemin = [.connexion(Preremplissage(installation: installation))]
    }

    /// La résidence ouverte, telle que la liste la connaît (profil compris).
    var ouverteAJour: Installation? {
        guard let ouverte else { return nil }
        return connues.liste.first { $0.adresse == ouverte.adresse } ?? ouverte
    }

    /// GET /config relu à chaque ouverture : une résidence rouverte par Face ID ne repasse
    /// pas par la découverte, et sa suspension (R6, #262) comme son contrat (#512, #473) ont pu
    /// changer depuis — le bandeau et les portes disent l'état servi (`ouverteAJour`). Un échec
    /// garde ce qui est connu ; les refus disent le reste.
    func relireLaConfiguration(_ installation: Installation) async {
        guard let servie = try? await service.decouvrir(installation.adresse),
            ouverte?.adresse == installation.adresse
        else { return }
        connues.noterServie(servie, pour: installation)
    }

    /// Relit le profil de l'utilisateur dans la résidence ouverte (GET /auth/me).
    func rafraichirProfil() async {
        // Une lecture partie hors ligne ne vaut pas pour une lecture fraîche, même si le réseau revient avant elle.
        let enLigne = consultation == nil
        // Lu ou non : ce qui attendait le compte s'ouvre ou se refuse (#926).
        defer { suivreCeQuiAttendLeCompte() }
        guard let installation = ouverte, let profil = try? await service.profil(installation) else { return }
        // Une lecture partie avant la déconnexion ne redit pas le compte qu'elle a effacé (#94).
        guard ouverte?.adresse == installation.adresse else { return }
        connues.noter(profil, pour: installation)
        // Répondu ailleurs, la question tombe ; une relecture ne la pose pas.
        if profil.moyensARevoir != true { moyensARevoir = nil }
        // En consultation, c'est la lecture gardée qui répond : elle ne compte pas.
        if enLigne && consultation == nil { mesureLue = installation.adresse }
        // Les publics servis (`acces_menu`, #355) peuvent retirer la page affichée — celle
        // d'un profil pas encore lu : l'app se pose alors sur l'accueil de la barre.
        let pages = pagesDeLaBarre(installation).map(\.id)
        if !pages.contains(onglet), onglet != Aiguillage.idPlus, EntreeFixe(rawValue: onglet) == nil {
            onglet = OrdrePages.accueil(pages)
        }
    }

    /// Quitter CETTE résidence : retour à la connexion, adresse et courriel pré-remplis —
    /// le premier écran (`EntreeView`), puisqu'elle reste la dernière ouverte.
    func deconnecter(_ installation: Installation) async {
        // Les pages vues partent tant que la session les rattache au compte.
        await audience.vider()
        // Les abonnés d'abord : leurs retraits demandent la session que la déconnexion va fermer.
        await abonnes.fermee(installation)
        let atteint = await service.deconnecter(installation)
        let injoignable = Langue.texte(
            "Le serveur n'a pas répondu : la session est effacée de cet appareil, il la révoquera à son expiration."
        )
        revenirALaConnexion(installation, avis: atteint ? nil : injoignable)
    }

    /// La session de cette résidence est close (déconnexion, ou refusée par le serveur) :
    /// retour à la connexion, adresse pré-remplie, avec ce que l'écran doit dire.
    func revenirALaConnexion(_ installation: Installation, avis: String?) {
        connues.oublierFaceID(installation)
        connues.oublierLeCompte(installation)
        audience.oublier()
        brouillons.oublier()
        mesureFermee = nil
        mesureLue = nil
        changerDeResidence = false
        ouverte = nil
        reconnue = installation
        chemin = []
        self.avis = avis
    }

    /// « Oublier toutes les résidences » : chaque session fermée, la liste vidée,
    /// retour à l'accueil — comme une app neuve.
    func oublierTout() async {
        await audience.vider()
        var injoignables = 0
        for installation in connues.liste {
            await abonnes.fermee(installation)
            let atteint = await service.deconnecter(installation)
            injoignables += atteint ? 0 : 1
        }
        connues.vider()
        brouillons.oublier()
        changerDeResidence = false
        ouverte = nil
        reconnue = nil
        chemin = []
        avis =
            injoignables == 0
            ? nil
            : Langue.texte("Certaines résidences n'ont pas répondu : leurs sessions sont effacées de cet appareil.")
    }
}
