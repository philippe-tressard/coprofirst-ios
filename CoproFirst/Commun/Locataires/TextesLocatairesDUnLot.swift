// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Les mots de « Deux locataires sur un même lot » et des locataires successifs, au mot près ceux du site
/// (`SecondsLocataires.svelte`, `LocatairesSuccessifs.svelte`, coprofirst v4.71.0) ; l'anglais est le sien.
enum TextesLocatairesDUnLot {
    static var titre: String { Langue.texte("Deux locataires sur un même lot") }
    static var aide: String {
        Langue.texte(
            """
            Une même famille, ou un nouveau locataire dont le prédécesseur est resté enregistré : dites lequel des \
            deux.
            """)
    }
    static var rienAConfirmer: String { Langue.texte("Rien à confirmer.") }
    static func memesFoyers(_ nombre: Int) -> String { "\(Langue.texte("Mêmes foyers")) (\(nombre))" }
    static var memeFoyer: String { Langue.texte("Même foyer") }
    static var memeFoyerEnregistre: String { Langue.texte("Même foyer enregistré") }
    static var enregistrerUnDepart: String { Langue.texte("Enregistrer un départ") }
    static var enregistrerLeDepart: String { Langue.texte("Enregistrer le départ") }
    static var departEnregistre: String { Langue.texte("Départ enregistré") }
    static var quiEstParti: String { Langue.texte("Qui est parti ?") }
    static var dateDuDepart: String { Langue.texte("Date du départ") }
    static var validerDAbord: String { Langue.texte("Validez d’abord son compte, plus haut.") }
    static func lotsRendus(_ lots: String) -> String {
        Langue.texte(
            """
            Lots rendus : \(lots). Les badges de ces lots passent à l’autre locataire. Si la personne partie a un \
            compte et plus aucun lot, elle passe dans les Départs.
            """)
    }

    /// L'hypothèse servie et sa teinte ; une valeur d'une résidence plus récente ne se devine pas.
    static func hypothese(_ code: String) -> (libelle: String, badge: String)? {
        switch code {
        case "meme_foyer": (memeFoyer, "badge-green")
        case "remplacement": (Langue.texte("Remplacement probable"), "badge-orange")
        case "a_confirmer": (Langue.texte("À confirmer"), "badge-gray")
        default: nil
        }
    }

    /// Ce qui suit un nom : son arrivée si on la connaît, et son compte.
    static func situation(_ locataire: LocataireDUnLot) -> String {
        let morceaux: [String?] = [
            locataire.arriveLe.map { Langue.texte("arrivée le \(FormatsDuSite.date($0))") },
            locataire.inscritLe.map { Langue.texte("compte créé le \(FormatsDuSite.date($0))") }
                ?? Langue.texte("sans compte"),
            locataire.aValider ? Langue.texte("compte à valider") : nil,
        ]
        return morceaux.compactMap { $0 }.joined(separator: Separateur.point)
    }

    /// Les lots, le propriétaire, et qui a confirmé le même foyer.
    static func lieu(_ cas: SecondLocataire) -> String {
        let morceaux: [String?] = [
            cas.lots.joined(separator: ", "),
            cas.proprietaire.map { Langue.texte("Propriétaire : \($0)") },
            cas.decideLe.map { jour in
                let auteur = cas.decidePar ?? Langue.texte("Conseil syndical")
                return Langue.texte("confirmé le \(FormatsDuSite.date(jour)) par \(auteur)")
            },
        ]
        return morceaux.compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: Separateur.point)
    }

    static var successifs: String { Langue.texte("👥 Locataires successifs, par lot") }
    static var successifsIllisibles: String { Langue.texte("Impossible de lire les locataires successifs") }

    /// « Nom · du … au … », avec ce qu'on sait des dates.
    static func passage(_ passage: LocatairesSuccessifsDUnLot.Passage) -> String {
        let debut = passage.depuis.map(FormatsDuSite.dateCourte)
        let fin = passage.jusquAu.map(FormatsDuSite.dateCourte)
        let dates: String =
            if passage.enPlace {
                debut.map { Langue.texte("depuis le \($0)") } ?? Langue.texte("en place")
            } else if let debut, let fin {
                Langue.texte("du \(debut) au \(fin)")
            } else if let fin {
                Langue.texte("jusqu’au \(fin)")
            } else {
                Langue.texte("parti, date inconnue")
            }
        return passage.nom + Separateur.point + dates
    }
}
