// SPDX-FileCopyrightText: 2027 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Les mots des gestes du parc (#943), repris du site (`BadgesCopropriete.svelte`, `FormulaireAcces.svelte`).
enum TextesSaisieAcces {
    static var enregistrerUn: String { Langue.texte("Enregistrer un accès") }
    static var corrigerTitre: String { Langue.texte("Corriger l’accès") }
    static var corrigerCelui: String { Langue.texte("Corriger cet accès") }
    static var enregistre: String { Langue.texte("Accès enregistré") }
    static func exporter(_ type: TypeAcces) -> String { Langue.texte("Exporter \(type.libelle)") }

    static var supprimer: String { Langue.texte("Supprimer") }
    static var supprime: String { Langue.texte("Accès supprimé") }
    static func supprimerTitre(_ acces: AccesDuParc) -> String {
        Langue.texte("Supprimer définitivement \(acces.type.libelle) \(acces.code) ?")
    }
    static var supprimerMessage: String {
        Langue.texte(
            """
            Pour un badge perdu ou rendu, préférer le statut : il garde la trace que ce badge a existé, \
            et donc qu’il circule.
            """)
    }
    /// « Supprimer, 4521 » : dépliés, les accès d'un porteur ont chacun leurs gestes (#950).
    static func geste(_ libelle: String, sur acces: AccesDuParc) -> String { "\(libelle), \(acces.code)" }

    static var abandonTitre: String { Langue.texte("Abandonner la saisie ?") }
    static var abandonner: String { Langue.texte("Abandonner la saisie") }
    static var continuer: String { Langue.texte("Continuer la saisie") }

    static var code: String { Langue.texte("Code") }
    static var codeExemple: String { Langue.texte("4521, 417D5927…") }
    static var codeAide: String { Langue.texte("La référence gravée sur l’objet, telle qu’elle s’y lit.") }
    static var type: String { TextesBadgesCS.type }
    static var etat: String { Langue.texte("État") }
    static var etatAide: String {
        Langue.texte(
            """
            Un badge perdu ou suspendu reste dans le parc : c’est ce qui permet de savoir qu’il circule. \
            Seul un administrateur peut retirer une ligne saisie par erreur.
            """)
    }

    static var aucun: String { Langue.texte("aucun") }
    static var renseigne: String { Langue.texte("renseigné") }
    static var note: String { Langue.texte("Note pour l’occupant") }
    static var noteExemple: String {
        Langue.texte("Ce qu’il ouvre depuis sa reprogrammation, où le rapporter…")
    }
    static var noteAide: String {
        Langue.texte(
            """
            Lue dans « Mes lots & accès » par les copropriétaires du lot et, s’il lui est remis, par le locataire. \
            Elle parle du badge : elle reste quand il change de mains.
            """)
    }
    static var commentaire: String { Langue.texte("Commentaire du conseil") }
    static var commentaireExemple: String { Langue.texte("Le motif d’une exception, une difficulté…") }
    static var commentaireAide: String {
        Langue.texte("Lu par le conseil syndical seul : le porteur ne le voit pas.")
    }
    static var dossier: String { Langue.texte("Dossier lié") }
    static var dossierExemple: String { "TK-241422" }
    static var dossierAide: String {
        Langue.texte(
            """
            Le geste s’inscrit alors dans le fil de ce dossier. Un numéro inconnu refuse l’enregistrement \
            plutôt que de perdre le lien en silence.
            """)
    }
}

/// Ce qu'un accès ouvre, tel que la feuille le dit.
enum TextesPortes {
    static var titre: String { Langue.texte("Accès") }

    /// Le résumé de la section repliée : ce qui est choisi, sinon ce que le serveur en fera.
    static func resume(_ saisie: SaisieAcces, suitLeLot: Bool) -> String {
        let n = saisie.portes.count
        if n > 0 {
            let nombre = FormatsDuSite.nombre(n)
            return n > 1 ? Langue.texte("\(nombre) lieux") : Langue.texte("\(nombre) lieu")
        }
        if saisie.detenteur == .prestataire { return Langue.texte("à choisir") }
        return suitLeLot ? Langue.texte("déduit du lot") : Langue.texte("ses accès fixes")
    }

    static func aide(_ saisie: SaisieAcces, suitLeLot: Bool) -> String {
        if saisie.detenteur == .prestataire { return aidePrestataire }
        return suitLeLot ? aideDuLot : aideFixes
    }
    private static var aideDuLot: String {
        Langue.texte(
            """
            Ce que le badge ouvre. Laissé vide à la création, il est déduit : le ou les bâtiments des lots du \
            porteur. Actif, il reçoit aussi d’office les accès fixes des badges, réglés dans Admin › Copropriété › \
            Périmètres, et la copropriété entière s’enregistre bâtiment par bâtiment. La proposition ne coche rien \
            d’elle-même : reprise, elle se retranche dans la liste avant d’enregistrer.
            """)
    }
    private static var aidePrestataire: String {
        Langue.texte(
            """
            Ce que le badge du prestataire ouvre, choisi par le conseil : rien ne se déduit, il n’a pas de lot. \
            Un Vigik actif qui ouvre un bâtiment reçoit aussi d’office les accès fixes des badges, réglés dans \
            Admin › Copropriété › Périmètres.
            """)
    }
    private static var aideFixes: String {
        Langue.texte(
            """
            Ce que la télécommande ouvre. Laissé vide, elle reçoit les accès fixes des télécommandes, réglés dans \
            Admin › Copropriété › Périmètres.
            """)
    }

    static var justifiees: String { Langue.texte("Ce que ses lots justifient") }
    static var reprendre: String { Langue.texte("Reprendre la proposition") }
    static var reprise: String { Langue.texte("Proposition reprise") }
    static var exception: String { Langue.texte("Exception décidée par le conseil syndical") }
    static var exceptionAide: String {
        Langue.texte(
            """
            Ce qu’il ouvre n’est alors ni complété ni jugé sur la règle de la copropriété. Le motif se note dans \
            le commentaire.
            """)
    }
}

/// « Lot et porteur » : à qui est l'accès, et qui l'a en main.
enum TextesDetenteur {
    static var titre: String { Langue.texte("Lot et porteur") }
    static var detenuPar: String { Langue.texte("Détenu par") }

    static func nom(_ detenteur: SaisieAcces.Detenteur) -> String {
        switch detenteur {
        case .lot: Langue.texte("Un lot ou un résident")
        case .personne: Langue.texte("Une personne extérieure")
        case .prestataire: Langue.texte("Un prestataire")
        case .stock: Langue.texte("Personne : il est en stock")
        }
    }

    static var stockAide: String {
        Langue.texte(
            """
            Il attend en réserve : ni lot, ni personne en main. Pour un Vigik, son bâtiment est celui qu’il ouvre, \
            dans « Accès ».
            """)
    }
    static var prestataire: String { TextesBadgesCS.prestataire }
    static var prestataireAide: String {
        Langue.texte(
            """
            Le ménage, l’ascensoriste : ni lot ni compte. La fiche se crée dans le carnet d’entretien, onglet \
            Prestataires ; personne n’est prévenu dans l’application.
            """)
    }
    static var lot: String { Langue.texte("Lot") }
    static var aucunLot: String { Langue.texte("— aucun lot —") }
    static var lotAide: String {
        Langue.texte("Le badge appartient au lot : tous ses copropriétaires en sont porteurs, conjoint compris.")
    }
    static var enMain: String { Langue.texte("En main") }
    static var personneDeConnu: String { Langue.texte("— personne de connu —") }
    static var enMainAide: String {
        Langue.texte("Qui l’a en main, si on le sait. Les locataires viennent de l’onglet Baux, inscrits ou non.")
    }
    static var locataires: String { Langue.texte("Locataires (Baux)") }
    static var comptes: String { Langue.texte("Comptes") }
    static var choisir: String { Langue.texte("— choisir un prestataire —") }
    static var aChercher: String { Langue.texte("Nom, lot…") }
}
