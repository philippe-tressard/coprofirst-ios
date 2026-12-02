// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import Testing

@testable import CoproFirst

/// Une valeur servie que l'app ne connaît pas encore (#444) : ni masquée, ni rangée dans une
/// catégorie trompeuse (#450, suite de #449). Pour chaque lecture, la décision : rester visible,
/// ne rien affirmer de faux.

/// Carnet : une origine inconnue n'est pas une affaire (son lien s'ouvre sur le site).
@Test func carnetUneOrigineInconnueNEstPasUneAffaire() {
    #expect(TextesCarnet.nature("affaire") == .affaire)
    #expect(TextesCarnet.nature("contrat") == .contrat)
    #expect(TextesCarnet.nature("audit_energetique") == .autre)
    #expect(Gouttiere.Nature.autre.abrege == "AUTRE")
}

/// Gestes de rôles : un geste inconnu est gardé (« à voir sur le site »), et la fiche ne dit plus
/// l'opérateur « désigné par l'exploitant ».
@Test func rolesUnGesteInconnuNeFaitPasDireDesigneParLExploitant() throws {
    let lus = try JSONDecoder().decode(
        Components.Schemas.GestesRoles.self, from: Data(#"{"operateur": "suspendre", "admin": "ajouter"}"#.utf8))
    #expect(GesteDeRole.servis(lus) == [GesteDeRole(role: "admin", geste: .ajouter)])
    #expect(GesteDeRole.inconnus(lus) == ["operateur"])
    var compte = UtilisateurAdmin(
        id: 1, prenom: "Camille", nom: "Exemple", email: "camille@example.com", statut: "copropriétaire",
        roles: ["operateur"],
        actif: true, emailVerifie: true, aDesLots: false, etiquettes: [:], ban: BanCommunaute(interdit: false),
        creeLe: .now)
    #expect(compte.operateurDesigneParLExploitant(instanceCommune: true), "sans aucun geste servi : désigné")
    compte.gestesInconnus = GesteDeRole.inconnus(lus)
    #expect(!compte.operateurDesigneParLExploitant(instanceCommune: true), "un geste inconnu est un geste")
    #expect(TextesUtilisateursAdmin.gesteInconnu("operateur").hasSuffix(ReplisServis.valeur))
}

/// Annuaire CS : une source inconnue du nom du syndic n'est pas une saisie.
@Test func annuaireUneSourceInconnueNEstPasUneSaisie() {
    #expect(SyndicCS(nomSyndicSource: "saisie", membres: []).nomSaisissable)
    #expect(SyndicCS(nomSyndicSource: "aucune", membres: []).nomSaisissable)
    #expect(!SyndicCS(nomSyndicSource: "contrat", membres: []).nomSaisissable)
    #expect(!SyndicCS(nomSyndicSource: "import_syndic", membres: []).nomSaisissable)
}

/// Renouvellements : une urgence inconnue ne prend pas la teinte de `futur`.
@Test func renouvellementsUneUrgenceInconnueNEstPasFuture() {
    func diagnostic(_ urgence: String?) -> DiagnosticAEcheance {
        DiagnosticAEcheance(id: 1, nom: "DPE", code: "dpe", permanent: false, urgence: urgence)
    }
    #expect(diagnostic("futur").urgenceConnue && diagnostic(nil).urgenceConnue)
    #expect(!diagnostic("imminent").urgenceConnue)
}

/// Renouvellements (#511) : aucun contrat ne disparaît du relevé — quelle que soit son urgence
/// servie, connue ou non, dans l'année ou hors d'elle, avec ou sans date de fin, il tombe dans
/// une des listes que la vue affiche.
@Test(arguments: [nil, "preavis", "annee", "futur", "imminent"] as [String?])
func renouvellementsAucunContratNeDisparait(urgence: String?) {
    var contrats: [ContratARenouveler] = []
    for dansLAnnee in [true, false] {
        for dateFin in ["2028-03-31", nil] as [String?] {
            contrats.append(
                ContratARenouveler(
                    id: contrats.count, libelle: "Contrat", prestataireNom: "Prestataire", nbNotations: 0,
                    dateDebut: "2024-01-01", dateFin: dateFin, echeanceDansLAnnee: dansLAnnee, urgence: urgence,
                    reconduit: false))
        }
    }
    let releve = Renouvellements(
        annee: 2026, preavisMois: 3, contratsEnPreavis: 0, echeancesContratsAnnee: 0, auditsAPlanifier: 0,
        contrats: contrats, diagnostics: [])
    let listes = releve.contratsDeLAnnee + releve.contratsFuturs + releve.contratsSansDate + releve.contratsAutres
    #expect(Set(listes.map(\.id)) == Set(contrats.map(\.id)), "urgence \(urgence ?? "absente")")
}

/// Renouvellements : l'urgence inconnue d'un contrat ne prend la teinte d'aucune autre (#511).
@Test func renouvellementsUneUrgenceInconnueDeContratNEstPasTeintee() {
    func contrat(_ urgence: String?) -> ContratARenouveler {
        ContratARenouveler(
            id: 1, libelle: "Contrat", prestataireNom: "P", nbNotations: 0, dateDebut: "2024-01-01",
            echeanceDansLAnnee: false, urgence: urgence, reconduit: false)
    }
    #expect(["preavis", "annee", "futur", nil].allSatisfy { contrat($0).urgenceConnue })
    #expect(!contrat("imminent").urgenceConnue)
}

/// Avis éphémère : un ton inconnu se dit « information », le plus neutre — la phrase servie dit
/// le reste (décision de #450 : aucun ton plus alarmant ni plus rassurant n'est affirmé).
@Test func avisUnTonInconnuResteNeutre() throws {
    let annonce = try JSONDecoder().decode(
        Components.Schemas.Annonce.self, from: Data(#"{"ton": "critique", "texte": "Compte gelé."}"#.utf8))
    #expect(PhraseAvis(annonce) == PhraseAvis(texte: "Compte gelé.", ton: .info))
}

/// Onglets : un statut inconnu n'ouvre pas les onglets réservés aux non-locataires et non-gestionnaires.
@Test func ongletsUnStatutInconnuNOuvrePasLesReserves() {
    let inconnu = DroitsOnglet(roles: ["résident"], role: nil, statut: "colocataire")
    #expect(inconnu.locataire && inconnu.gestionnaire)
    let connu = DroitsOnglet(roles: ["propriétaire"], role: nil, statut: "copropriétaire_résident")
    #expect(!connu.locataire && !connu.gestionnaire)
    #expect(RolesUtilisateur.statutConnu("") && !RolesUtilisateur.statutConnu("colocataire"))
}

/// Profil : seule une demande approuvée ou rejetée rouvre le formulaire.
@Test func profilUnEtatInconnuNEstPasUneDemandeClose() {
    #expect(DemandeModificationView.etatsClos == ["approuvee", "rejetee"])
    #expect(!DemandeModificationView.etatsClos.contains("en_revue"))
}

/// Bail : un statut inconnu reste avec les baux en cours (lots loués, vue par locataire).
@Test func bailUnStatutInconnuResteEnCours() {
    #expect(Bail.enCours("actif") && Bail.enCours("en_cours_sortie") && !Bail.enCours("termine"))
    #expect(Bail.enCours("suspendu"))
}

/// Suppression du compte : un statut inconnu n'est pas « aucune demande ».
@Test func suppressionUnStatutInconnuNEstPasAucuneDemande() {
    func demande(_ statut: String) -> DemandeSuppressionCompte {
        DemandeSuppressionCompte(id: 1, statut: statut, creeLe: .now, traiteeLe: nil, delaiJours: 30)
    }
    #expect(demande("ouverte").ouverte && !demande("ouverte").inconnue)
    #expect(!demande("traitee").inconnue && !demande("retiree").inconnue)
    #expect(demande("en_revue").inconnue)
}

/// Filtres : un type inconnu reste visible sous « Tous », et sa carte dit son type par la phrase
/// de repli (#449) — rien n'est rangé à tort sous un autre filtre (décision de #450).
@Test func filtresUnTypeInconnuResteSousTousSansAutreFiltre() {
    #expect(RolesUtilisateur.libelleStatut("colocataire") == ReplisServis.statut)
}
