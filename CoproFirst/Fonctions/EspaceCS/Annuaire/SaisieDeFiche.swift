// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Observation
import SwiftUI

/// La saisie d'une fiche de l'annuaire, de la frappe à l'enregistrement (#924). Une fiche renommée peut rester liée à
/// l'inscrit d'avant, et montrer sa photo aux résidents : la question se pose AVANT l'envoi quand la réponse est là,
/// après sinon — la fiche est alors enregistrée, et la feuille reste ouverte pour délier.
@MainActor
@Observable
final class SaisieDeFiche<Membre: FicheAnnuaire> {
    typealias Rapprocher = @MainActor (RapprochementEnSaisie.Question) async throws -> Rapprochement

    /// « Fiche liée à un autre inscrit » : garder ce lien, ou revenir à la fiche.
    struct Demande: Equatable {
        let fiche: String
        let inscrit: String
        /// La fiche est déjà enregistrée, le lien avec elle.
        let enregistree: Bool
    }

    var membre: Membre
    private(set) var rapprochement = RapprochementEnSaisie(localiser: Membre.logee)
    private(set) var envoi = false
    private(set) var erreur: String?
    var demande: Demande?
    private var resteLiee = false

    @ObservationIgnored private let rapprocher: Rapprocher
    @ObservationIgnored private let envoyer: @MainActor (Membre) async throws -> Membre
    @ObservationIgnored private let garder: @MainActor (Membre) -> Void
    /// Ce que l'enregistrement attend, au plus, de la question d'une dernière frappe.
    @ObservationIgnored private let attente: Duration

    /// `envoyer` rend la fiche RETENUE par le serveur ; `garder` retient un lien gardé après l'enregistrement.
    init(
        _ membre: Membre, attente: Duration = .seconds(4),
        rapprocher: @escaping Rapprocher,
        envoyer: @escaping @MainActor (Membre) async throws -> Membre,
        garder: @escaping @MainActor (Membre) -> Void
    ) {
        self.membre = membre
        self.attente = attente
        self.rapprocher = rapprocher
        self.envoyer = envoyer
        self.garder = garder
    }

    /// Une fiche se nomme : un prénom ou un nom, au moins.
    var complete: Bool { membre.prenom?.nulSiVide != nil || membre.nom?.nulSiVide != nil }

    /// La fiche est enregistrée et garde un lien qu'on voulait revoir ; la phrase part avec le lien.
    var avertissement: String? {
        resteLiee && membre.lien.userId != nil ? TextesAnnuaireCS.resteLiee(membre.lien.inscrit) : nil
    }

    var aucunInscrit: Bool {
        rapprochement.sansCorrespondance(prenom: membre.prenom, nom: membre.nom, lien: membre.lien)
    }

    func frappe(_ champ: ChampDuNom) {
        resteLiee = false
        rapprochement.frappe(champ, prenom: membre.prenom, nom: membre.nom, lien: &membre.lien)
    }

    func delier() { rapprochement.delier(&membre.lien) }

    /// Pose la question de la dernière frappe, après sa pause.
    func demander(apres pause: Duration = RapprochementEnSaisie.pause) async {
        guard let question = rapprochement.question else { return }
        let issue = await question.poser(apres: pause, rapprocher)
        withAnimation(.snappy) {
            switch issue {
            case .annulee: break
            case .echec: rapprochement.echec(de: question)
            case .trouve(let trouve): repondre(a: question, trouve)
            }
        }
    }

    private func repondre(a question: RapprochementEnSaisie.Question, _ trouve: Rapprochement) {
        if let logement = rapprochement.reponse(a: question, trouve, lien: &membre.lien) { membre.loger(logement) }
    }

    /// Vrai : la fiche est enregistrée et rien ne reste à trancher, la feuille se ferme.
    func enregistrer() async -> Bool {
        envoi = true
        defer { envoi = false }
        erreur = nil
        resteLiee = false
        // Une frappe dont la réponse n'est pas là : on la demande d'abord, sans y suspendre l'enregistrement.
        if let question = rapprochement.question {
            let rapprocher = rapprocher
            if let trouve = await Attendre.auPlus(attente, { try await rapprocher(question) }) {
                repondre(a: question, trouve)
            }
        }
        if aTrancher(enregistree: false) { return false }
        do {
            let retenue = try await envoyer(membre)
            // Le numéro d'une fiche neuve, sans quoi un second envoi l'ajouterait encore ; et le lien du serveur.
            membre.id = retenue.id
            membre.nomServi = retenue.nomServi
            membre.lien = retenue.lien
            rapprochement.enregistre()
            return !aTrancher(enregistree: true)
        } catch {
            withAnimation(.snappy) { erreur = ErreurService.depuis(error).phrase }
            return false
        }
    }

    private func aTrancher(enregistree: Bool) -> Bool {
        guard membre.lien.aTrancher else { return false }
        demande = Demande(
            fiche: membre.nomAffiche, inscrit: membre.lien.inscrit ?? FormatsDuSite.tiret, enregistree: enregistree)
        return true
    }

    /// « Garder le lien » : la fiche part, ou la feuille se ferme si elle est déjà partie.
    func garderLeLien(_ demande: Demande) async -> Bool {
        membre.lien.garde = true
        guard demande.enregistree else { return await enregistrer() }
        garder(membre)
        return true
    }

    func revenirALaFiche(_ demande: Demande) {
        withAnimation(.snappy) { resteLiee = demande.enregistree }
    }
}

enum Attendre {
    /// La réponse de `faire`, ou `nil` passé `duree` : on rend la main sans attendre la requête, même si elle ne
    /// s'interrompt pas.
    @MainActor
    static func auPlus<Valeur: Sendable>(
        _ duree: Duration, _ faire: @escaping @MainActor () async throws -> Valeur
    ) async -> Valeur? {
        let (reponses, depot) = AsyncStream.makeStream(of: Valeur?.self)
        let requete = Task { depot.yield(try? await faire()) }
        let minuterie = Task {
            try? await Task.sleep(for: duree)
            depot.yield(nil)
        }
        defer {
            requete.cancel()
            minuterie.cancel()
        }
        for await reponse in reponses { return reponse }
        return nil
    }
}
