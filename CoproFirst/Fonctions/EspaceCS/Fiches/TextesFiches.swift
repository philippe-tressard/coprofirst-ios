// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Les mots de « Fiches » (#746), ceux du site (`RechercheFiches.svelte`, `FichePersonne.svelte`,
/// `FicheSansCompte.svelte`, `FicheLot.svelte` et leurs tables, coprofirst v4.30.0). Les libellés servis (statut,
/// rôle, lien, type, état) n'y sont pas : ils arrivent dans la langue du lecteur.
enum TextesFiches {
    // La recherche
    static var recherche: String { Langue.texte("Mercier, 214, bâtiment 2…") }
    static var chercher: String { Langue.texte("Chercher") }
    static var personnes: String { Langue.texte("Personnes") }
    static var lots: String { Langue.texte("Lots") }
    static var ou: String { Langue.texte("Où") }
    static var situation: String { Langue.texte("Situation") }
    static var tousBatiments: String { Langue.texte("Tous les bâtiments") }
    static var tousEtages: String { Langue.texte("Tous les étages") }
    static var toutesNatures: String { Langue.texte("Toutes les natures de lot") }
    static var tousLiens: String { Langue.texte("Tous les liens") }
    static var bailOuNon: String { Langue.texte("Avec ou sans bail") }
    static var avecBail: String { Langue.texte("Bail en cours") }
    static var sansBail: String { Langue.texte("Sans bail en cours") }
    static var badgeOuNon: String { Langue.texte("Avec ou sans badge") }
    static var avecBadge: String { Langue.texte("Avec badge ou télécommande") }
    static var sansBadge: String { Langue.texte("Sans badge ni télécommande") }
    static var verifierOuNon: String { Langue.texte("À vérifier ou non") }
    static var verifierSeulement: String { Langue.texte("À vérifier seulement") }
    static var filtrerBatiment: String { Langue.texte("Filtrer par bâtiment") }
    static var filtrerEtage: String { Langue.texte("Filtrer par étage") }
    static var filtrerNature: String { Langue.texte("Filtrer par nature de lot") }
    static var filtrerLien: String { Langue.texte("Filtrer par lien au lot") }
    static var filtrerBail: String { Langue.texte("Filtrer par bail") }
    static var filtrerBadge: String { Langue.texte("Filtrer par badge ou télécommande") }
    static var filtrerAVerifier: String { Langue.texte("Filtrer ce qui est à vérifier") }
    static var effacer: String { Langue.texte("Tout effacer") }
    static var erreurListe: String { Langue.texte("Impossible d’afficher les fiches") }
    static var aucunLot: String { Langue.texte("Aucun lot") }
    static var aucunePersonne: String { Langue.texte("Aucune personne") }
    static var rien: String { Langue.texte("Rien ne correspond à ces filtres : élargissez la recherche.") }

    static func nombre(_ n: Int, _ objet: CriteresFiches.Objet) -> String {
        let nombre = FormatsDuSite.nombre(n)
        switch objet {
        case .lots: return n > 1 ? Langue.texte("\(nombre) lots") : Langue.texte("\(nombre) lot")
        case .personnes: return n > 1 ? Langue.texte("\(nombre) personnes") : Langue.texte("\(nombre) personne")
        }
    }

    static func nombreAVerifier(_ n: Int) -> String { Langue.texte("\(FormatsDuSite.nombre(n)) à vérifier") }

    // Une résidence qui ne sert pas encore les fiches à l'app
    static var plusTardTitre: String { Langue.texte("Les fiches ne sont pas encore servies à l’application") }
    static var plusTard: String {
        Langue.texte("Elles s’ouvriront ici à la prochaine mise à jour de la résidence.")
    }
    static var espaceSurLeSite: String { Langue.texte("Ouvrir l’Espace CS sur le site") }

    // Les sections
    static var identite: String { Langue.texte("Identité et contact") }
    static var lotsEtLiens: String { Langue.texte("Lots et liens") }
    static var baux: String { Langue.texte("Baux") }
    static var mandatsEtDelegations: String { Langue.texte("Mandats et délégations") }
    static var mandats: String { Langue.texte("Mandats de gestion") }
    static var acces: String { Langue.texte("Badges et télécommandes") }
    static var dossiers: String { Langue.texte("Dossiers") }
    static var participation: String { Langue.texte("Participation") }
    static var compte: String { Langue.texte("Compte") }
    static var bien: String { Langue.texte("Le bien") }
    static var personnesLiees: String { Langue.texte("Personnes liées") }
    static var documents: String { Langue.texte("Documents") }
    static var aVerifier: String { Langue.texte("À vérifier") }

    // Leurs vides
    static var aucunLotRattache: String { Langue.texte("Aucun lot rattaché.") }
    static var aucunBail: String { Langue.texte("Aucun bail enregistré.") }
    static var aucunMandat: String { Langue.texte("Aucun mandat de gestion.") }
    static var aucuneDelegation: String { Langue.texte("Aucune délégation.") }
    static var aucunAcces: String { Langue.texte("Aucun badge ni télécommande.") }
    static var aucunDossier: String { Langue.texte("Aucun dossier.") }
    static var aucuneLiaison: String { Langue.texte("Personne n’est rattaché à ce lot.") }
    static var aucunDocument: String { Langue.texte("Aucun document rattaché.") }
    static var rienAVerifier: String { Langue.texte("Rien à vérifier.") }

    // Les champs
    static var personne: String { Langue.texte("Personne") }
    static var lot: String { Langue.texte("Lot") }
    static var profil: String { Langue.texte("Profil") }
    static var societe: String { Langue.texte("Société") }
    static var habite: String { Langue.texte("Habite") }
    static var proprietaireDeclare: String { Langue.texte("Propriétaire déclaré") }
    static var occupant: String { Langue.texte("Occupant") }
    static var coproprietaire: String { Langue.texte("Copropriétaire") }
    static var lien: String { Langue.texte("Lien") }
    static var connuPar: String { Langue.texte("Connu par") }
    static var compteAuMemeNom: String { Langue.texte("Compte au même nom") }
    static var aSavoir: String { Langue.texte("À savoir") }
    static var autresLots: String { Langue.texte("Autres lots") }
    static var locataire: String { Langue.texte("Locataire") }
    static var bailleur: String { Langue.texte("Bailleur") }
    static var mandataire: String { Langue.texte("Mandataire") }
    static var pour: String { Langue.texte("Pour") }
    static var periode: String { Langue.texte("Période") }
    static var objets: String { Langue.texte("Objets remis, notes") }
    static var enCours: String { Langue.texte("En cours") }
    static var termine: String { Langue.texte("Terminé") }
    static var ouvertLe: String { Langue.texte("Ouvert le") }
    static var closLe: String { Langue.texte("Clos le") }
    static var porteur: String { Langue.texte("Porteur") }
    static var auteur: String { Langue.texte("Auteur") }
    static var batiment: String { Langue.texte("Bâtiment") }
    static var tantiemes: String { Langue.texte("Tantièmes") }
    static var compteActif: String { Langue.texte("Compte actif") }
    static var compteInactif: String { Langue.texte("Compte inactif") }
    static var communaute: String { Langue.texte("Communauté") }
    static var creeLe: String { Langue.texte("Créé le") }
    static var derniereConnexion: String { Langue.texte("Dernière connexion") }
    static var jamais: String { Langue.texte("Jamais") }
    static var adresseVerifiee: String { Langue.texte("Adresse vérifiée") }
    static var fermeLe: String { Langue.texte("Compte fermé le") }
    static var commandes: String { Langue.texte("Commandes en attente") }
    static var changementDeProfil: String { Langue.texte("Changement de profil") }
    static var demandeEnAttente: String { Langue.texte("Une demande attend le conseil syndical") }

    /// Ce qui nomme une personne sans compte, sur le code servi (`sources`).
    static func source(_ code: String) -> String {
        switch code {
        case "bail": Langue.texte("Un bail en cours")
        case "fichier": Langue.texte("Le fichier des lots")
        default: ReplisServis.valeur
        }
    }

    static func publieLe(_ jour: Date) -> String { Langue.texte("Publié le \(FormatsDuSite.date(jour))") }

    static func ouiNon(_ valeur: Bool) -> String { valeur ? Langue.texte("Oui") : Langue.texte("Non") }

    /// « Charges générales : 120 / 10 000 ».
    static func tantieme(_ cle: String, _ part: String) -> String { Langue.texte("\(cle) : \(part)") }

    /// « 1 × Télécommande — Logement 21 (lot 15) (18 déc. 2026) ».
    static func commande(_ commande: CommandeDeFiche) -> String {
        let quoi = [quantite(commande.quantite, commande.type), commande.lotNom].compactMap { $0 }
        return "\(quoi.joined(separator: Separateur.tiret)) (\(FormatsDuSite.date(commande.creeLe)))"
    }

    /// « 2 × Clé de la porte palière ».
    static func quantite(_ n: Int, _ quoi: String) -> String { "\(FormatsDuSite.nombre(n)) × \(quoi)" }

    /// « 1 mars 2026 → 28 févr. 2029 ».
    static func duAu(_ debut: String?, _ fin: String?) -> String {
        FormatsDuSite.date(debut) + Separateur.fleche + FormatsDuSite.date(fin)
    }

    static func periode(_ bail: BailDeFiche) -> String {
        EntreeDuBail.lue(bail.entree, connue: bail.entreeConnue) { FormatsDuSite.date($0) }
            + Separateur.fleche + FormatsDuSite.date(bail.sortie)
    }

    /// L'accès à la Communauté, sur le code servi (`communaute_exclusion`).
    static func accesCommunaute(_ compte: CompteDeFiche) -> String {
        switch compte.exclusion {
        case nil: Langue.texte("Accès ouvert")
        case "definitif": Langue.texte("Exclusion définitive")
        case "probatoire": Langue.texte("Suspension jusqu’au \(FormatsDuSite.date(compte.excluJusquAu))")
        default: ReplisServis.etat
        }
    }

    // La participation
    static func sondages(_ n: Int) -> String { Langue.texte("Sondages votés (\(FormatsDuSite.nombre(n)))") }
    static func idees(_ n: Int) -> String { Langue.texte("Idées proposées (\(FormatsDuSite.nombre(n)))") }
    static func annonces(_ n: Int) -> String { Langue.texte("Petites annonces (\(FormatsDuSite.nombre(n)))") }
    static var aucunSondage: String { Langue.texte("Aucun sondage voté.") }
    static var aucuneIdee: String { Langue.texte("Aucune idée proposée.") }
    static var aucuneAnnonce: String { Langue.texte("Aucune petite annonce.") }
    static var sensDesVotes: String { Langue.texte("Le sens des votes n’est jamais consulté.") }

    /// Revenir à la fiche d'où l'on vient, dans la colonne de l'iPad.
    static var retour: String { Langue.texte("Retour") }

    // Le pied
    static func pied(le jour: Date, deSoi: Bool = false) -> String {
        Langue.texte("Fiche établie le \(FormatsDuSite.date(jour))") + Separateur.point
            + (deSoi ? documentPersonnel : Langue.texte("confidentielle, réservée au conseil syndical"))
    }
    static var documentPersonnel: String { Langue.texte("document personnel") }
    static var planSurLeSite: String { Langue.texte("Le plan de vos lots reste sur le site.") }
    static var exporterEnPDF: String { Langue.texte("Exporter en PDF") }
    static var enPreparation: String { Langue.texte("En préparation") }
    static var exportImpossible: String { Langue.texte("Erreur lors de l’export.") }
    static var surLeSite: String { Langue.texte("L’export en PDF et le plan des lots restent sur le site.") }
}
