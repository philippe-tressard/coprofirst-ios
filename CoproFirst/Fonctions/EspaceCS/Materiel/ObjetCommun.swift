// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// Une clé, un matériel ou un stock de consommables de la copropriété (`ObjetRead`, coprofirst#4362, #910,
/// #927) : la clé du toit, le trousseau du local technique, la tondeuse, les ampoules — ce que le conseil
/// garde, prête ou consomme, et doit pouvoir retrouver.
///
/// Ce qu'il reste (`disponibles`), l'état, la tournée (`aVerifier`), le lieu en clair de ce
/// qu'une clé ouvre (`ouvreLibelle`) arrivent SERVIS : l'app ne les recalcule pas. Chaque geste
/// rend l'objet tel qu'il est devenu ; l'écran le remplace.
struct ObjetCommun: Identifiable, Hashable, Sendable {
    let id: Int
    /// Le CODE servi : `cle`, `materiel` ou `consommable` (`NatureObjet`) — ou un type qu'un serveur plus récent
    /// ajoute, lu tel quel : il ne se prête pas (`sePrete`).
    var nature: String
    /// Ce qui est écrit sur l'étiquette : « C-04 ».
    var repere: String
    var libelle: String
    var quantite = 1
    var perdus = 0
    /// Les exemplaires à leur place : ni sortis, ni perdus.
    var disponibles = 1
    /// Le CODE servi : `disponible`, `sorti`, `en_panne`, `introuvable`, `epuise` (`EtatObjet`).
    var etat = EtatObjet.disponible.rawValue
    /// Personne ne l'a eu sous les yeux depuis un an.
    var aVerifier = false
    /// Ce que la clé ouvre — des CODES ; le lieu en clair est `ouvreLibelle`.
    var perimetreCible: [String] = []
    /// SERVI ; vide quand on ne sait pas ce que la clé ouvre.
    var ouvreLibelle = ""
    var rangement: String
    /// SERVI (contrat 4.56.0, #934) : le périmètre du rangement en clair, « Bât. 2 › Caves » ; vide quand il
    /// n'est pas précisé.
    var rangementLieu = ""
    /// Les CODES du périmètre du rangement ; vide : non précisé.
    var rangementPerimetre: [String] = []
    var enPanne = false
    var note: String?
    var photos: [String] = []
    var vuLe: Date?
    var vuParNom: String?
    var archivee = false
    var creeLe: Date = .distantPast
    /// Les exemplaires dehors, le plus ancien d'abord.
    var sorties: [Detention] = []
    /// Le dernier exemplaire revenu ou perdu.
    var derniere: Detention?
}

/// Un exemplaire hors de sa place, ou revenu (`DetentionRead`) : qui l'a eu, depuis quand,
/// jusqu'à quand.
struct Detention: Identifiable, Hashable, Sendable {
    var id: Int
    /// Le CODE servi : `compte`, `prestataire`, `exterieur` ; `inconnu` quand le compte a été
    /// supprimé ou le nom effacé par la conservation.
    var genre = "compte"
    var nom: String
    var fonction: String?
    var telephone: String?
    var courriel: String?
    /// C'est le lecteur (servi) : l'écran lui dit « Je rends ».
    var moi = false
    var prisLe: Date = .distantPast
    /// Un jour civil, `AAAA-MM-JJ` ; `nil` : garde permanente, sans rappel.
    var retourPrevu: String?
    /// SERVI : le jour attendu est passé.
    var enRetard = false
    var renduLe: Date?
    var perdu = false
    var saisiParNom: String?
    var renduParNom: String?
}

extension ObjetCommun {
    init(_ lu: Components.Schemas.ObjetRead) {
        self.init(
            id: lu.id, nature: lu.nature.brute, repere: lu.repere, libelle: lu.libelle, quantite: lu.quantite,
            perdus: lu.perdus, disponibles: lu.disponibles, etat: lu.etat.brute, aVerifier: lu.aVerifier,
            perimetreCible: lu.perimetreCible ?? [], ouvreLibelle: lu.ouvreLibelle, rangement: lu.rangement,
            rangementLieu: lu.rangementLieu, rangementPerimetre: lu.rangementPerimetre ?? [], enPanne: lu.enPanne,
            note: lu.note, photos: lu.photosUrls ?? [], vuLe: lu.vuLe, vuParNom: lu.vuParNom,
            archivee: lu.archivee, creeLe: lu.creeLe, sorties: (lu.sorties ?? []).map(Detention.init),
            derniere: lu.derniere.map(Detention.init))
    }
}

extension Detention {
    init(_ lu: Components.Schemas.DetentionRead) {
        self.init(
            id: lu.id, genre: lu.genre.brute, nom: lu.nom, fonction: lu.fonction, telephone: lu.telephone,
            courriel: lu.courriel, moi: lu.moi ?? false, prisLe: lu.prisLe, retourPrevu: lu.retourPrevu,
            enRetard: lu.enRetard ?? false, renduLe: lu.renduLe, perdu: lu.perdu ?? false,
            saisiParNom: lu.saisiParNom, renduParNom: lu.renduParNom)
    }
}

/// Les natures que l'app connaît, dans l'ordre du site (`NATURES_OBJET`) ; une nature servie qu'elle ne
/// connaît pas se lit quand même (`ObjetCommun.nature`, le code).
enum NatureObjet: String, CaseIterable, Identifiable, Sendable {
    case cle, materiel, consommable
    var id: String { rawValue }

    /// Celles qu'une fiche NEUVE peut prendre : un stock se crée sur le site (divergence déclarée, #927).
    static let creables: [NatureObjet] = [.cle, .materiel]

    /// Ce qu'une fiche de ce type admet d'exemplaires, la règle du serveur (`gestes._exiger_quantite`), écrite ici
    /// seulement : le contrat ne publie que la borne la plus large, celle d'un stock (`LimitesMateriel.quantiteMax`,
    /// #946).
    var quantites: ClosedRange<Int> {
        switch self {
        case .cle, .materiel: 1...99
        case .consommable: 0...LimitesMateriel.quantiteMax
        }
    }
}

/// L'état que le serveur sert (`lecture.etat`) : un seul mot pour la carte.
enum EtatObjet: String, CaseIterable, Sendable {
    case disponible, sorti, enPanne = "en_panne", introuvable, epuise
}
