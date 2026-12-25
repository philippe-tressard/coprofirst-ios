// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

// `MaFiche` porte moins de champs que `FichePersonne` : des autres personnes, le NOM seul. Son propre schéma, lu
// vers le modèle des fiches — ni compte, ni référence, ni coordonnées : rien ne s'ouvre ni ne s'appelle.

extension FicheDePersonne {
    init(_ lu: Components.Schemas.MaFiche) {
        self.init(
            compte: CompteDeFiche(lu.compte), lots: (lu.lots ?? []).map(LotDeFiche.init),
            baux: (lu.baux ?? []).map(BailDeFiche.init), mandats: (lu.mandats ?? []).map(MandatDeFiche.init),
            delegations: (lu.delegations ?? []).map(DelegationDeFiche.init),
            acces: (lu.acces ?? []).compactMap(AccesDeFiche.init),
            dossiers: (lu.affaires ?? []).map(DossierDeFiche.init),
            participation: lu.participation.map(ParticipationDeFiche.init) ?? ParticipationDeFiche(),
            commandes: (lu.commandes ?? []).map(CommandeDeFiche.init),
            demandeDeProfil: lu.demandeProfilEnAttente ?? false)
    }
}

extension PersonneDeFiche {
    init(_ lu: Components.Schemas.PersonneNommee) {
        self.init(nom: lu.nom)
    }
}

extension LotDeFiche {
    init(_ lu: Components.Schemas.LotDeMaFiche) {
        self.init(
            id: lu.id, nom: lu.nomDuLot, type: lu.libelleTypeComplet.nulSiVide,
            situation: SituationDeFiche.ligne(lu.batimentSituation, lu.etageLibelleComplet),
            lien: lu.typeLienLibelle?.nulSiVide, occupants: (lu.occupants ?? []).map(PersonneDeFiche.init),
            coproprietaires: (lu.coproprietaires ?? []).map(PersonneDeFiche.init))
    }
}

extension BailDeFiche {
    init(_ lu: Components.Schemas.BailDeMaFiche) {
        self.init(
            id: lu.id, lotId: lu.lotId, lotNom: lu.lotNom?.nulSiVide ?? FormatsDuSite.tiret,
            locataire: PersonneDeFiche(lu.locataire), bailleur: PersonneDeFiche(lu.bailleur),
            statut: lu.statut, entree: lu.dateEntree, entreeConnue: lu.dateEntreeConnue ?? true,
            sortie: lu.dateSortieReelle ?? lu.dateSortiePrevue, objets: (lu.objets ?? []).map(ObjetRemis.init),
            notes: lu.notes?.nulSiVide)
    }
}

extension MandatDeFiche {
    init(_ lu: Components.Schemas.MandatDeMaFiche) {
        self.init(
            id: lu.id, lotId: lu.lotId, lotNom: lu.lotNom?.nulSiVide ?? FormatsDuSite.tiret,
            mandataire: PersonneDeFiche(lu.mandataire), bailleur: PersonneDeFiche(lu.bailleur),
            debut: lu.dateDebut, fin: lu.dateFin, actif: lu.actif)
    }
}

extension DelegationDeFiche {
    /// Sans compte ni code d'état : les noms, et le libellé servi.
    init(_ lue: Components.Schemas.DelegationDeMaFiche) {
        self.init(
            id: lue.id, mandant: PersonneDeFiche(nom: lue.mandantNom), aidant: PersonneDeFiche(nom: lue.aidantNom),
            statut: LibelleTeinte(lue.statutLibelle?.nulSiVide ?? ReplisServis.etat, "badge-gray"),
            debut: lue.dateDebut, fin: lue.dateFin)
    }
}

extension AccesDeFiche {
    /// `note_occupant` est la note ADRESSÉE à l'occupant : elle ne passe jamais par `commentaire`, qui est au conseil.
    init?(_ lu: Components.Schemas.AccesDeMaFiche) {
        guard let type = TypeAcces(rawValue: lu.typeAcces) else { return nil }
        self.init(
            acces: AccesDuParc(
                type: type, numero: lu.id, code: lu.code, porteurNom: lu.porteurNom, porteurRang: 0,
                lotLibelle: lu.lotLibelle, statut: lu.statut, chezLocataire: lu.chezLocataire ?? false,
                locataireNom: lu.locataireNom?.nulSiVide, perimetreLibelle: lu.perimetreLibelle,
                personneExterieure: lu.personneExterieure.map {
                    PersonneExterieure(id: 0, fonction: $0.fonction, nom: $0.nom)
                }),
            lotId: lu.lotId, porteurs: (lu.porteurs ?? []).map(PersonneDeFiche.init),
            noteOccupant: lu.noteOccupant?.nulSiVide)
    }
}

extension DossierDeFiche {
    init(_ lu: Components.Schemas.AffaireDeMaFiche) {
        self.init(
            id: lu.id, numero: lu.numero, titre: lu.titre, etat: lu.etatLibelle?.nulSiVide, clos: lu.close ?? false,
            lotNom: lu.lotNom?.nulSiVide, auteur: PersonneDeFiche(lu.auteur), ouvertLe: lu.creeLe, closLe: lu.fermeLe)
    }
}
