// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// La fiche d'une personne (`FichePersonne.svelte`) : du plus stable — qui elle est, ses lots — à ce qui
/// demande un geste. Ce que le serveur ne sert pas ne s'y trouve pas : le sens d'un vote, une session.
struct FicheDePersonneView: View {
    let fiche: FicheDePersonne
    let source: SourceDesFiches
    @Environment(\.palette) private var palette

    var body: some View {
        let compte = fiche.compte
        CadreDeFiche(titre: compte.nomAffiche, aVerifier: fiche.aVerifier) {
            PastilleTeinte(
                libelle: compte.profil, badge: TablesAdmin.teintesStatutCompte[compte.statut] ?? "badge-gray",
                compacte: true)
            PastilleTeinte(
                libelle: compte.actif ? TextesFiches.compteActif : TextesFiches.compteInactif,
                badge: compte.actif ? "badge-green" : "badge-gray", compacte: true)
            ForEach(compte.roles, id: \.self) { role in
                PastilleTeinte(libelle: role, badge: "badge-blue", compacte: true)
            }
        } sections: {
            SectionDeFiche(titre: TextesFiches.identite) { identite }
            SectionDeFiche(
                titre: TextesFiches.lotsEtLiens, compte: fiche.lots.count, vide: fiche.lots.isEmpty,
                messageVide: TextesFiches.aucunLotRattache
            ) {
                ForEach(fiche.lots) { lot in CarteDuLotLie(lot: lot, source: source) }
            }
            SectionBaux(baux: fiche.baux, source: source)
            SectionDeFiche(
                titre: TextesFiches.mandatsEtDelegations, compte: fiche.mandats.count + fiche.delegations.count
            ) {
                CartesDesMandats(mandats: fiche.mandats, source: source)
                delegations
            }
            SectionAcces(acces: fiche.acces, vers: .lot, source: source)
            SectionDossiers(dossiers: fiche.dossiers, source: source)
            SectionDeFiche(titre: TextesFiches.participation, compte: fiche.participation.total) { participation }
            SectionDeFiche(titre: TextesFiches.compte) { vieDuCompte }
        }
    }

    private var identite: some View {
        let compte = fiche.compte
        return Carte {
            VStack(alignment: .leading, spacing: 8) {
                LigneFiche(libelle: TextesFiches.profil, valeur: compte.profil)
                if let societe = [compte.societe, compte.fonction].compactMap({ $0 })
                    .joined(separator: Separateur.tiret).nulSiVide
                {
                    LigneFiche(libelle: TextesFiches.societe, valeur: societe)
                }
                if let habite = compte.habite { LigneFiche(libelle: TextesFiches.habite, valeur: habite) }
                if let proprietaire = compte.proprietaireDeclare {
                    LigneFiche(libelle: TextesFiches.proprietaireDeclare, valeur: proprietaire)
                }
                CoordonneesView(email: compte.courriel, telephone: compte.telephone)
            }
        }
    }

    @ViewBuilder private var delegations: some View {
        if fiche.delegations.isEmpty { VideDeFiche(texte: TextesFiches.aucuneDelegation) }
        ForEach(fiche.delegations) { delegation in
            let statut = delegation.libelleStatut
            Carte {
                VStack(alignment: .leading, spacing: 8) {
                    PastilleTeinte(libelle: statut.libelle, badge: statut.badge, compacte: true)
                    LigneVersFiche(
                        libelle: TextesDelegations.personneAidee, valeur: delegation.mandantNom,
                        cible: .personne(delegation.mandantId), source: source)
                    LigneVersFiche(
                        libelle: TextesDelegations.aidant, valeur: delegation.aidantNom,
                        cible: .personne(delegation.aidantId), source: source)
                    LigneFiche(
                        libelle: TextesFiches.periode,
                        valeur: TextesFiches.duAu(delegation.dateDebut, delegation.dateFin))
                }
            }
        }
    }

    private var participation: some View {
        let part = fiche.participation
        return Carte {
            VStack(alignment: .leading, spacing: 14) {
                LigneFiche(
                    libelle: TextesFiches.communaute, valeur: TextesFiches.accesCommunaute(fiche.compte))
                liste(TextesFiches.sondages(part.sondages.nombre), part.sondages, TextesFiches.aucunSondage)
                VideDeFiche(texte: TextesFiches.sensDesVotes)
                liste(TextesFiches.idees(part.idees.nombre), part.idees, TextesFiches.aucuneIdee)
                liste(TextesFiches.annonces(part.annonces.nombre), part.annonces, TextesFiches.aucuneAnnonce)
            }
        }
    }

    private func liste(_ titre: String, _ part: ParticipationDeFiche.Part, _ vide: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(titre).font(.subheadline.weight(.semibold)).foregroundStyle(palette.text)
            if part.elements.isEmpty { VideDeFiche(texte: vide) }
            ForEach(part.elements) { element in
                VStack(alignment: .leading, spacing: 1) {
                    Text(element.titre).font(.body).foregroundStyle(palette.text)
                    Text(FormatsDuSite.date(element.date)).font(.footnote).foregroundStyle(palette.textMuted)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private var vieDuCompte: some View {
        let compte = fiche.compte
        return Carte {
            VStack(alignment: .leading, spacing: 8) {
                LigneFiche(libelle: TextesFiches.creeLe, valeur: FormatsDuSite.date(compte.creeLe))
                LigneFiche(
                    libelle: TextesFiches.derniereConnexion,
                    valeur: compte.derniereConnexion.map { FormatsDuSite.dateHeure($0) } ?? TextesFiches.jamais)
                LigneFiche(
                    libelle: TextesFiches.adresseVerifiee, valeur: TextesFiches.ouiNon(compte.courrielVerifie))
                if let fermeLe = compte.fermeLe {
                    LigneFiche(libelle: TextesFiches.fermeLe, valeur: FormatsDuSite.date(fermeLe))
                }
                if !fiche.commandes.isEmpty {
                    LigneFiche(
                        libelle: TextesFiches.commandes,
                        valeur: fiche.commandes.map(TextesFiches.commande).joined(separator: "\n"))
                }
                if fiche.demandeDeProfil {
                    LigneFiche(libelle: TextesFiches.changementDeProfil, valeur: TextesFiches.demandeEnAttente)
                }
            }
        }
    }
}

extension CompteDeFiche {
    /// Le profil en clair, tel que servi.
    var profil: String { statutLibelle ?? RolesUtilisateur.libelleStatut(statut) }
}

/// Un lot de la personne : son nom ouvre la fiche du lot ; tous ses occupants et, quand il n'est pas à elle
/// seule, ses copropriétaires s'y lisent et s'ouvrent.
private struct CarteDuLotLie: View {
    let lot: LotDeFiche
    let source: SourceDesFiches
    @Environment(\.palette) private var palette

    var body: some View {
        CarteQuiOuvre(
            etape: .fiche(.lot(lot.id)), noms: lot.noms, source: source, identifiant: "fiche.lien.lot.\(lot.id)"
        ) { avecNoms in
            VStack(alignment: .leading, spacing: 6) {
                FlowCapsules {
                    Text(lot.nom).font(.headline).foregroundStyle(palette.text)
                    if let lien = lot.lien { PastilleTeinte(libelle: lien, badge: "badge-blue", compacte: true) }
                }
                if let situation = SituationDeFiche.ligne(lot.type, lot.situation) {
                    Text(situation).font(.subheadline).foregroundStyle(palette.textMuted)
                }
                if avecNoms {
                    noms(TextesFiches.occupant, lot.occupants)
                    noms(TextesFiches.coproprietaire, lot.coproprietaires)
                }
            }
        }
    }

    @ViewBuilder private func noms(_ libelle: String, _ personnes: [PersonneDeFiche]) -> some View {
        if !personnes.isEmpty {
            LigneFiche(libelle: libelle, valeur: personnes.map(\.nomSitue).joined(separator: "\n"))
        }
    }
}

extension LotDeFiche {
    var noms: [NomDeFiche] {
        occupants.map { NomDeFiche(libelle: TextesFiches.occupant, personne: $0) }
            + coproprietaires.map { NomDeFiche(libelle: TextesFiches.coproprietaire, personne: $0) }
    }
}
