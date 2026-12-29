// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Une icône du bandeau d'une affaire. L'ORDRE est celui de la rangée du site
/// (`ActionsTicket.svelte`, arbitré le 18/08/2026) : Partager (🔗 jusqu'à coprofirst#3164) · 🚩 · 💬 · 🔄 · ✏️ · options · 📦.
///
/// ✏️ modifie l'AFFAIRE (décision du 10/11/2026, #91) ; corriger une suite de son
/// Historique attend que le serveur en serve le droit (coprofirst#2646).
enum GesteAffaire: String, CaseIterable, Identifiable, Sendable {
    case partager, signaler, repondre, suite, modifier, options, archiver

    var id: String { rawValue }

    var libelle: String {
        switch self {
        case .partager: Langue.texte("Partager")
        case .signaler: TextesSignalement.titre
        case .repondre: Langue.texte("Répondre")
        case .suite: Langue.texte("Ajouter une suite")
        // « Modifier » tout court, comme le site : on est sur l'affaire.
        case .modifier: Langue.texte("Modifier")
        case .options: Langue.texte("Options")
        case .archiver: Langue.texte("Archiver")
        }
    }

    /// Le symbole SF le plus proche de l'icône du site (`IconeAction`, Lucide).
    var symbole: String {
        switch self {
        case .partager: "square.and.arrow.up"
        case .signaler: "flag"
        case .repondre: "text.bubble"
        case .suite: "arrow.triangle.2.circlepath"
        case .modifier: "pencil"
        case .options: "ellipsis.circle"
        case .archiver: "archivebox"
        }
    }

    /// Les icônes offertes à CE lecteur, dans l'ordre du site. Chaque droit est celui
    /// que le serveur sert avec l'affaire ; l'app n'en ajoute aucun, elle en retire :
    /// - Partager à tous : l'adresse ne donne pas plus d'accès que l'écran (`MenuPartage`) ;
    /// - 🚩 à qui la lit sans pouvoir la corriger, hors des Archives — son auteur, le
    ///   conseil et l'administration ont d'autres gestes —, si l'installation le sert
    ///   (`moderation` : `installation.sert(.plancher)`, coprofirst#2861, #286, #313) ;
    /// - 💬 au lecteur que la route accepte, sauf au conseil syndical et à
    ///   l'administration — eux suivent l'affaire par 🔄 (décision du 10/11/2026,
    ///   divergence iOS déclarée) ; jamais sur une actualité ni une affaire fusionnée
    ///   (`gesteReponse` du site) ;
    /// - ✏️ et les options au lecteur qui peut CORRIGER l'affaire (`peut_corriger`, comme
    ///   le site, #127) — l'auteur d'une affaire engagée le garde ;
    /// - 📦 tant que l'affaire n'est pas aux Archives.
    static func offerts(pour affaire: DetailAffaire, conseil: Bool, moderation: Bool = false) -> [GesteAffaire] {
        allCases.filter { geste in
            switch geste {
            case .partager: true
            case .signaler: moderation && !affaire.droits.corriger && !affaire.archivee
            case .repondre: affaire.droits.repondre && !conseil && !affaire.estActualite && !affaire.fusionnee
            case .suite: affaire.droits.changerEtat
            case .modifier, .options: affaire.droits.corriger
            case .archiver: affaire.droits.archiver && !affaire.archivee
            }
        }
    }
}

/// Une option de mise en avant (`OPTIONS_TICKET` du site) : générée avec ses mots
/// (`OptionsDuSite`) ; l'app n'y ajoute que son symbole, celui de l'icône du site.
typealias OptionAffaire = OptionsDuSite.Option

extension OptionsDuSite.Option: Identifiable {
    var id: String { cle }

    var symbole: String { cle == "epingle" ? "pin" : "bolt" }

    func active(dans affaire: DetailAffaire) -> Bool {
        cle == "epingle" ? affaire.epingle : affaire.urgente
    }

    static var toutes: [Self] { OptionsDuSite.affaire }
}

/// Ce que « Ajouter une suite » envoie : un commentaire, ou un nouvel état — garder
/// l'état courant fait de l'entrée un simple commentaire (`EvolForm` du site, R3).
struct SaisieSuite: Hashable, Sendable {
    let statutActuel: String
    /// Choisir un autre état décoche la pause — il la lève au serveur ; y revenir rend la case d'origine.
    var statut: String {
        didSet {
            guard statut != oldValue, var neuve = pause else { return }
            neuve.cochee = !changeEtat && neuve.actuelle != nil
            pause = neuve
        }
    }
    var contenu = ""
    /// La case « En stand-by » (#879) ; `nil` : elle ne s'offre pas, et la Suite n'en dit rien.
    var pause: PauseDeSuite?
    /// La date de fin d'un dossier à confirmer (#881) ; `nil` : elle ne s'offre pas.
    var fin: FinDeSuite?

    init(affaire: DetailAffaire, pause: PauseDeSuite? = nil, fin: FinDeSuite? = nil) {
        statutActuel = affaire.statut
        statut = affaire.statut
        self.pause = pause
        self.fin = fin
    }

    /// Les états proposés : le cycle d'une affaire, tel que le serveur le sert avec elle
    /// (`proposable`, #105 — `etatsDeLaSuite` du site). Une actualité n'en a pas ici — son
    /// suivi (`SUIVI_ACTUALITE_OPTIONS`) reste au site.
    static func etats(pour affaire: DetailAffaire) -> [ReferentielsAffaires.Statut] {
        affaire.estActualite ? [] : affaire.referentiels.proposables
    }

    /// Ce que la liste « État » d'une Suite montre : les états proposés, et celui du dossier en tête s'il n'en
    /// est pas (un état que la résidence sert sans le proposer) — sans lui, la liste s'ouvrait sur une ligne vide.
    /// Le garder fait un commentaire : il ne s'envoie jamais.
    static func choix(pour affaire: DetailAffaire) -> [ReferentielsAffaires.Statut] {
        let etats = etats(pour: affaire)
        guard !etats.isEmpty, !etats.contains(where: { $0.code == affaire.statut }) else { return etats }
        let courant = ReferentielsAffaires.Statut(
            code: affaire.statut,
            libelle: StatutsAffaire.libelle(affaire.statut, servi: affaire.statutLibelle, dans: affaire.referentiels),
            clos: affaire.close, colonne: nil)
        return [courant] + etats
    }

    var changeEtat: Bool { statut != statutActuel }
    var texte: String { contenu.trimmingCharacters(in: .whitespacesAndNewlines) }
    var prete: Bool { !texteRequis || !texte.isEmpty }
    var type: String { changeEtat ? "etat" : "commentaire" }
}
