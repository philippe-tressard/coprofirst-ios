// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Observation
import SwiftUI

/// Une liste chargée : où elle en est, et ses éléments. Une erreur ne se montre
/// jamais comme une liste vide (le site non plus).
struct ListeChargee<Element: Sendable>: Sendable {
    enum Phase: Equatable, Sendable {
        case chargement
        case pret
        case erreur(ErreurService)
    }

    var phase = Phase.chargement
    var elements: [Element] = []
}

/// L'écran Communauté : qui regarde, quels onglets lui sont ouverts, et les quatre listes.
@MainActor @Observable
final class EtatCommunaute {
    /// Ce qui est ouvert à ce compte : la règle générée des onglets (un gestionnaire
    /// n'a que l'Avis), et la conclusion du serveur (`communaute_motif_refus`).
    enum Acces: Equatable {
        case verification
        case ouvert([OngletCommunaute])
        /// Tout est fermé ; la phrase est celle du serveur.
        case ferme(String)
        case erreur(ErreurService)
    }

    private(set) var acces = Acces.verification
    private(set) var moi: MoiCommunaute?
    var sondages = ListeChargee<SondageResume>()
    var idees = ListeChargee<Idee>()
    var annonces = ListeChargee<Annonce>()
    var avis = ListeChargee<AvisResident>()
    private(set) var gestionnaireAvis = false
    /// `peut_creer` servi (GET /sondages/gestes, #87) : illisible, il vaut « non ».
    private(set) var peutCreerUnSondage = false
    private(set) var monAvisId: Int?
    /// La phrase d'un geste réussi ou manqué, montrée un instant en bas de l'écran.
    var bandeau: PhraseDuGeste?

    var onglets: [OngletCommunaute] {
        if case .ouvert(let onglets) = acces { return onglets }
        return []
    }

    /// La rubrique ouverte : celle qu'on a choisie ou qu'une alerte demande (#809), la première si le compte
    /// ne l'ouvre pas. Tant que l'accès n'est pas lu, rien ne la refuse.
    func rubrique(_ demandee: String) -> OngletCommunaute {
        if let rubrique = OngletCommunaute(rawValue: demandee), onglets.isEmpty || onglets.contains(rubrique) {
            return rubrique
        }
        return onglets.first ?? .sondages
    }

    /// GET /auth/me, puis les rubriques que la règle des onglets ouvre. Un motif de
    /// refus que la réserve n'explique pas (une suspension) ferme tout, l'Avis
    /// compris : l'écran dit alors la phrase du serveur, mot pour mot.
    func ouvrir(_ installation: Installation, avec service: any ServiceCommunaute) async {
        do {
            let lu = try await service.moiCommunaute(installation)
            moi = lu
            let ouverts = OngletCommunaute.ouverts(lu.droits)
            withAnimation(.snappy) {
                if let motif = lu.motifRefus, !lu.droits.gestionnaire || ouverts.isEmpty {
                    acces = .ferme(motif)
                } else {
                    acces = .ouvert(ouverts)
                }
            }
        } catch {
            withAnimation(.snappy) { acces = .erreur(ErreurService.depuis(error)) }
        }
    }

    func charger(_ onglet: OngletCommunaute, _ installation: Installation, avec service: any ServiceCommunaute) async {
        switch onglet {
        case .sondages:
            await remplir(\.sondages) {
                async let sondages = service.sondagesCommunaute(installation)
                async let creer = try? service.peutCreerUnSondage(installation)
                let (lus, peutCreer) = (try await sondages, await creer ?? false)
                await MainActor.run { self.peutCreerUnSondage = peutCreer }
                return lus
            }
        case .idees: await remplir(\.idees) { try await service.idees(installation) }
        case .annonces: await remplir(\.annonces) { try await service.annonces(installation) }
        case .avis: await chargerAvis(installation, avec: service)
        }
    }

    private func chargerAvis(_ installation: Installation, avec service: any ServiceCommunaute) async {
        await remplir(\.avis) {
            let liste = try await service.avisCommunaute(installation)
            await MainActor.run {
                self.gestionnaireAvis = liste.gestionnaire
                self.monAvisId = liste.monAvisId
            }
            return liste.avis
        }
    }

    private func remplir<Element: Sendable>(
        _ chemin: ReferenceWritableKeyPath<EtatCommunaute, ListeChargee<Element>>,
        _ appel: () async throws -> [Element]
    ) async {
        if self[keyPath: chemin].elements.isEmpty { self[keyPath: chemin].phase = .chargement }
        do {
            let lus = try await appel()
            withAnimation(.snappy) {
                self[keyPath: chemin].elements = lus
                self[keyPath: chemin].phase = .pret
            }
        } catch {
            // La fiche reprise au pliage couvre sa liste, qui cesse de lire : ce n'est pas un échec (#865).
            if Task.isCancelled { return }
            withAnimation(.snappy) { self[keyPath: chemin].phase = .erreur(ErreurService.depuis(error)) }
        }
    }

    /// Un geste : la phrase du site s'il réussit, celle de l'erreur sinon ; puis la
    /// liste de l'onglet se relit — elle dit ce que le serveur a retenu.
    func agir(
        _ reussite: String, recharger onglet: OngletCommunaute?, _ installation: Installation,
        avec service: any ServiceCommunaute, _ geste: () async throws -> String?
    ) async -> Bool {
        do {
            let phrase = try await geste()
            withAnimation(.snappy) { bandeau = PhraseDuGeste(texte: phrase ?? reussite, reussi: true) }
            if let onglet { await charger(onglet, installation, avec: service) }
            return true
        } catch {
            withAnimation(.snappy) { bandeau = PhraseDuGeste(texte: ErreurService.depuis(error).phrase, reussi: false) }
            return false
        }
    }

    /// Le vote sur une idée se voit tout de suite ; le serveur confirme ou défait.
    func basculerVote(_ idee: Idee, _ installation: Installation, avec service: any ServiceCommunaute) async {
        guard let rang = idees.elements.firstIndex(where: { $0.id == idee.id }) else { return }
        let avant = idees.elements
        withAnimation(.snappy) {
            idees.elements[rang].monVote.toggle()
            idees.elements[rang].nbVotes += idees.elements[rang].monVote ? 1 : -1
        }
        let reussi = await agir(Langue.texte("Vote enregistré"), recharger: .idees, installation, avec: service) {
            try await service.voterIdee(idee.id, dans: installation)
        }
        if !reussi { withAnimation(.snappy) { idees.elements = avant } }
    }

    /// « Signaler au conseil syndical » : rien ne change à l'écran, une phrase le confirme.
    func signaler(
        _ cible: CibleCommunaute, motif: String, _ installation: Installation, avec service: any ServiceCommunaute
    ) async {
        _ = await agir(TextesSignalement.transmis, recharger: nil, installation, avec: service) {
            try await service.signalerAuConseil(cible.signalement, motif: motif, dans: installation)
            return nil
        }
    }

    /// « Masquer ce que publie… » (#286) : le serveur filtre, l'onglet se relit — ce que
    /// publie cette personne le quitte.
    @discardableResult
    func masquer(
        _ auteur: AuteurAMasquer, recharger onglet: OngletCommunaute, _ installation: Installation,
        avec service: any ServiceCommunaute
    ) async -> Bool {
        await agir(TextesMasquage.masque(auteur.nom), recharger: onglet, installation, avec: service) {
            try await service.masquer(auteur, dans: installation)
            return nil
        }
    }
}

extension EtatCommunaute {
    /// Les gestes du fil des réponses d'une idée ou d'une annonce : chacun dit sa phrase
    /// et relit l'onglet ; signaler demande d'abord un motif (`signaler`, de l'écran).
    func gestesReponses(
        _ cible: CibleCommunaute, onglet: OngletCommunaute, _ installation: Installation,
        avec service: any ServiceCommunaute, signaler: @escaping @MainActor (ReponseCommunaute) -> Void
    ) -> GestesReponses {
        GestesReponses(
            publier: { contenu in
                await self.agir(Langue.texte("Réponse publiée"), recharger: onglet, installation, avec: service) {
                    try await service.repondreCommunaute(contenu, a: cible, dans: installation)
                    return nil
                }
            },
            retirer: { reponse in
                _ = await self.agir(Langue.texte("Réponse supprimée"), recharger: onglet, installation, avec: service) {
                    try await service.supprimerReponseCommunaute(reponse.id, de: cible, dans: installation)
                    return nil
                }
            },
            signaler: signaler)
    }
}

/// Une phrase montrée un instant : « Vote enregistré », ou l'erreur.
struct PhraseDuGeste: Equatable, Identifiable {
    let id = UUID()
    let texte: String
    let reussi: Bool
}
