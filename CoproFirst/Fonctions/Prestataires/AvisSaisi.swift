// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// La saisie d'un avis (`FormulaireNotation.svelte`, `GesteNoter.svelte`, #207) : l'état,
/// les motifs cochés, le texte libre, l'affaire jugée et la confirmation de l'ajout.
///
/// Le commentaire enregistré se COMPOSE comme sur le site : la phrase générée par les
/// cases (`phraseGeneree`), puis le texte libre (`commentaireComplet`). Corriger un avis
/// RECOCHE ses cases (`decomposerCommentaire`). Les motifs et les débuts de phrase sont
/// générés (`TablesNotations`), et le générateur échoue si la forme de la phrase change.
struct AvisSaisi: Hashable, Sendable {
    var etat: String?
    var forts: Set<String> = []
    var faibles: Set<String> = []
    var libre = ""
    /// L'affaire jugée ; `nil` : un avis sur le prestataire en général.
    var affaire: Int?
    var confirmeAjout = false

    init() {}

    /// Un avis qu'on corrige : son état, ses cases recochées, son texte libre, son affaire.
    init(corrigeant avis: AvisPrestataire) {
        etat = avis.etat
        let lu = Self.decomposer(avis.commentaire)
        (forts, faibles, libre) = (Set(lu.forts), Set(lu.faibles), lu.libre)
        affaire = avis.ticketId
    }

    /// La phrase des cases cochées, dans l'ordre du site ; vide si rien n'est coché.
    var genere: String {
        Self.phrase(
            forts: TablesNotations.pointsForts.filter(forts.contains),
            faibles: TablesNotations.pointsFaibles.filter(faibles.contains))
    }

    /// L'aperçu « Commentaire généré » (#593, coprofirst#3416) : la phrase dans la langue de
    /// l'auteur, par la règle de lecture de l'historique (`rendu`) ; `genere`, en français, reste
    /// ce qui part. Les traductions se donnent pour un test, comme à `rendu`.
    func apercu(
        prefixes: [String: String] = TablesNotations.prefixesRendus,
        motifs: [String: String] = TablesNotations.libellesMotifs
    ) -> String {
        Self.rendu(genere, prefixes: prefixes, motifs: motifs)
    }

    /// Le commentaire enregistré : la phrase générée, puis le texte libre.
    var commentaire: String {
        [genere, libre.trimmingCharacters(in: .whitespacesAndNewlines)].filter { !$0.isEmpty }
            .joined(separator: TablesNotations.avantLibre)
    }

    /// Ce qui retient l'avis, avec les mots du site — `nil` quand il peut partir.
    /// `ajoutRequis` : l'affaire choisie n'a pas encore ce prestataire pour intervenant.
    func refus(ajoutRequis: Bool, prestataire: String) -> String? {
        guard let etat else { return TextesSaisieAvis.choisirEtat }
        if etat == "mauvais" && commentaire.isEmpty { return TextesSaisieAvis.mauvaisSansCommentaire }
        if ajoutRequis && !confirmeAjout { return TextesSaisieAvis.confirmerAjout(prestataire) }
        return nil
    }

    /// Ce qui part, quand rien ne retient l'avis.
    func envoi(prestataire: Int, contrat: Int?, ajoutRequis: Bool) -> EnvoiAvis? {
        guard let etat, refus(ajoutRequis: ajoutRequis, prestataire: "") == nil else { return nil }
        return EnvoiAvis(
            prestataireId: prestataire, contratId: contrat, etat: etat,
            commentaire: commentaire.isEmpty ? nil : commentaire, affaire: affaire,
            confirmerAjout: ajoutRequis && confirmeAjout)
    }
}

extension AvisSaisi {
    /// `phraseGeneree` : « Points forts : a, b. Points faibles : c. ».
    static func phrase(forts: [String], faibles: [String]) -> String {
        [(TablesNotations.phraseForts, forts), (TablesNotations.phraseFaibles, faibles)]
            .filter { !$0.1.isEmpty }
            .map { $0.0 + $0.1.joined(separator: TablesNotations.entreMotifs) + TablesNotations.finDeGroupe }
            .joined(separator: TablesNotations.entreGroupes)
    }

    /// `decomposerCommentaire` : la première ligne n'est reprise comme phrase générée que
    /// si chacun de ses motifs est dans les listes — sinon c'est un texte libre qui y
    /// ressemble, et il reste libre.
    static func decomposer(_ commentaire: String?) -> CommentaireDecompose {
        let texte = commentaire ?? ""
        let lignes = texte.components(separatedBy: TablesNotations.avantLibre)
        let premiere = lignes[0].trimmingCharacters(in: .whitespaces)
        let fin = NSRegularExpression.escapedPattern(for: TablesNotations.finDeGroupe)
        let motif =
            "^(?:\(NSRegularExpression.escapedPattern(for: TablesNotations.phraseForts))(.+?)\(fin))?\\s*"
            + "(?:\(NSRegularExpression.escapedPattern(for: TablesNotations.phraseFaibles))(.+?)\(fin))?$"
        guard let expression = try? NSRegularExpression(pattern: motif),
            let trouve = expression.firstMatch(
                in: premiere, range: NSRange(premiere.startIndex..., in: premiere))
        else { return CommentaireDecompose(libre: texte) }
        func motifs(_ groupe: Int) -> [String] {
            Range(trouve.range(at: groupe), in: premiere).map {
                premiere[$0].components(separatedBy: TablesNotations.entreMotifs)
            } ?? []
        }
        let (forts, faibles) = (motifs(1), motifs(2))
        let reconnus =
            forts.count + faibles.count > 0 && forts.allSatisfy(TablesNotations.pointsForts.contains)
            && faibles.allSatisfy(TablesNotations.pointsFaibles.contains)
        guard reconnus else { return CommentaireDecompose(libre: texte) }
        return CommentaireDecompose(
            forts: forts, faibles: faibles, libre: lignes.dropFirst().joined(separator: TablesNotations.avantLibre))
    }
}

extension AvisSaisi {
    /// `RENDU_COMMENTAIRE` (#553) : le commentaire enregistré, dans la langue appliquée. Seule la
    /// phrase générée se traduit — ses débuts de groupe, ses motifs, ce que `renduTraduits`
    /// nomme ; le texte libre se rend à l'octet. Un commentaire non reconnu, ou que rien ne
    /// traduit (un lecteur en français), se rend tel qu'il est enregistré.
    static func rendu(_ commentaire: String) -> String {
        rendu(commentaire, prefixes: TablesNotations.prefixesRendus, motifs: TablesNotations.libellesMotifs)
    }

    /// La règle, ses traductions données : `prefixes` (début enregistré → rendu), `motifs`.
    static func rendu(_ commentaire: String, prefixes: [String: String], motifs: [String: String]) -> String {
        let lu = decomposer(commentaire)
        guard !(lu.forts.isEmpty && lu.faibles.isEmpty) else { return commentaire }
        let traduits = TablesNotations.renduTraduits
        func groupe(_ debut: String, _ champDebut: String, _ liste: [String], _ champMotifs: String) -> String? {
            guard !liste.isEmpty else { return nil }
            var rendu = debut
            if traduits.contains(champDebut), let traduit = prefixes[debut] {
                // La clé est le début sans son espace finale : l'espace se remet après.
                rendu = traduit + String(debut.reversed().prefix(while: \.isWhitespace).reversed())
            }
            // Un motif reconnu est dans les listes, donc dans `motifs` : le repli ne sert pas (comme `ChampsAvis`).
            let noms = traduits.contains(champMotifs)
                ? liste.map { ReplisServis.libelle($0, dans: motifs, repli: ReplisServis.valeur) } : liste
            return rendu + noms.joined(separator: TablesNotations.entreMotifs) + TablesNotations.finDeGroupe
        }
        let rendue = [
            groupe(TablesNotations.phraseForts, "prefixeForts", lu.forts, "pointsForts"),
            groupe(TablesNotations.phraseFaibles, "prefixeFaibles", lu.faibles, "pointsFaibles"),
        ].compactMap { $0 }.joined(separator: TablesNotations.entreGroupes)
        guard rendue != phrase(forts: lu.forts, faibles: lu.faibles) else { return commentaire }
        guard let saut = commentaire.range(of: TablesNotations.avantLibre) else { return rendue }
        return rendue + commentaire[saut.lowerBound...]
    }
}

/// Un commentaire relu (`CommentaireDecompose` du site) : les cases qu'il cochait, et le
/// texte libre qui suit.
struct CommentaireDecompose: Hashable, Sendable {
    var forts: [String] = []
    var faibles: [String] = []
    var libre: String
}

/// Ce qu'un avis envoie (`NotationCreate`, `NotationUpdate`).
struct EnvoiAvis: Hashable, Sendable {
    var prestataireId: Int
    var contratId: Int?
    var etat: String
    var commentaire: String?
    var affaire: Int?
    /// Vrai seulement quand l'affaire n'a pas ce prestataire et que l'ajout est confirmé.
    var confirmerAjout: Bool
}

/// Une affaire qu'un avis peut juger (`AffaireAvis`, `GET /prestataires/affaires-a-noter`) —
/// servies triées : celles où le prestataire intervient, puis les autres.
struct AffaireANoter: Hashable, Sendable, Identifiable {
    let id: Int
    var numero: String
    var titre: String
    /// Le prestataire y figure déjà ; sinon, le noter l'y ajoute, après confirmation.
    var intervient: Bool
    var intervenants: String
}

extension AffaireANoter {
    init(_ lue: Components.Schemas.AffaireAvis) {
        self.init(
            id: lue.id, numero: lue.numero, titre: lue.titre, intervient: lue.intervient,
            intervenants: lue.intervenants)
    }
}

/// Les mots de la saisie d'un avis — ceux de `GesteNoter`, `FormulaireNotation`,
/// `ChoixAffaireAvis` et `NotationsPrestataire`.
enum TextesSaisieAvis {
    static var noter: String { Langue.texte("⭐ Noter") }
    static var titreNoter: String { Langue.texte("Noter") }
    static var modifier: String { Langue.texte("Modifier cet avis") }
    static var retirer: String { Langue.texte("Retirer cet avis") }
    static var gestes: String { Langue.texte("Gestes de l'avis") }
    static var etatGroupe: String { Langue.texte("État de l'intervention") }
    static var pointsForts: String { Langue.texte("Points forts") }
    static var pointsFaibles: String { Langue.texte("Points faibles") }
    static var commentaireGenere: String { Langue.texte("Commentaire généré") }
    static var rienDeCoche: String { Langue.texte("Rien de coché pour l’instant.") }
    static var commentaireLibre: String { Langue.texte("Commentaire libre") }
    static var aideLibre: String { Langue.texte("(facultatif, sauf pour « Mauvais »)") }
    static var choisirEtat: String { Langue.texte("Choisissez l'état : Mauvais, Neutre ou Excellent") }
    static var mauvaisSansCommentaire: String {
        Langue.texte("Un avis « Mauvais » doit être justifié par un commentaire")
    }
    static func confirmerAjout(_ prestataire: String) -> String {
        Langue.texte("Confirmez l'ajout de \(prestataire) à l'affaire choisie")
    }
    static var enregistree: String { Langue.texte("Notation enregistrée") }
    static var modifie: String { Langue.texte("Avis modifié") }
    static var retire: String { Langue.texte("Avis retiré.") }
    static var suppressionImpossible: String { Langue.texte("Suppression impossible") }

    // Le choix de l'affaire (`ChoixAffaireAvis.svelte`)
    static var affaireConcernee: String { Langue.texte("Affaire concernée") }
    static var rechercheAffaire: String { Langue.texte("Numéro, titre, équipement, mot du suivi…") }
    static var changer: String { Langue.texte("Changer") }
    static func avec(_ prestataire: String) -> String {
        prestataire.isEmpty ? Langue.texte("Avec ce prestataire") : Langue.texte("Avec \(prestataire)")
    }
    static var autresAffaires: String { Langue.texte("Autres affaires") }
    static var rechercheEnCours: String { Langue.texte("Recherche dans le suivi, les messages et les pièces jointes…") }
    static var aucuneAffaire: String { Langue.texte("Aucune affaire ne correspond.") }
    static var sansAffaire: String { Langue.texte("Sans affaire, l’avis porte sur le prestataire en général.") }
    static func ajouter(_ prestataire: String, a titre: String) -> String {
        Langue.texte("Ajouter \(prestataire) comme intervenant de « \(titre) » (son avis y sera rattaché)")
    }

    // Le retrait (`NotationsPrestataire.supprimer`)
    static var confirmerRetrait: String { Langue.texte("Retirer l’avis") }
    /// Ce que VoiceOver lit du bouton : « Retirer l’avis de Conseil syndical ».
    static func retirerDe(_ avis: AvisPrestataire) -> String {
        avis.auteurNom.map { Langue.texte("Retirer l’avis de \($0)") } ?? Langue.texte("Retirer l’avis de ce membre")
    }
    /// La confirmation du retrait : l'état, l'auteur, le commentaire s'il y en a un — une phrase
    /// entière par cas (#540).
    static func retrait(_ avis: AvisPrestataire) -> String {
        let etat = EtatAvis.libelle(avis.etat)
        let auteur = avis.auteurNom.map { Langue.texte("État « \(etat) » de \($0)") }
            ?? Langue.texte("État « \(etat) » de un membre du CS")
        return auteur + (avis.commentaire.map { "\(Separateur.tiret)« \($0) »" } ?? "") + "\n\n"
            + Langue.texte("La suppression est définitive, et la moyenne du prestataire sera recalculée.")
    }
}
