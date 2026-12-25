// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

// Les fiches servies, par les types générés — le MÊME branchement pour le service réel et l'API simulée.

extension FicheDePersonne {
    init(_ lu: Components.Schemas.FichePersonne) {
        self.init(
            compte: CompteDeFiche(lu.compte), lots: (lu.lots ?? []).map(LotDeFiche.init),
            baux: (lu.baux ?? []).map(BailDeFiche.init),
            mandats: (lu.mandats ?? []).map(MandatDeFiche.init),
            delegations: (lu.delegations ?? []).map(DelegationDeFiche.init),
            acces: (lu.acces ?? []).compactMap(AccesDeFiche.init),
            dossiers: (lu.affaires ?? []).map(DossierDeFiche.init),
            participation: lu.participation.map(ParticipationDeFiche.init) ?? ParticipationDeFiche(),
            commandes: (lu.commandes ?? []).map(CommandeDeFiche.init),
            demandeDeProfil: lu.demandeProfilEnAttente ?? false,
            aVerifier: (lu.aVerifier ?? []).map(ConstatDuLot.init))
    }
}

extension CommandeDeFiche {
    init(_ lu: Components.Schemas.CommandeFiche) {
        self.init(
            id: lu.id, type: lu.typeLibelle, quantite: lu.quantite, lotNom: lu.lotNom?.nulSiVide, creeLe: lu.creeLe)
    }
}

extension FicheSansCompte {
    init(_ lu: Components.Schemas.FicheSansCompte) {
        self.init(
            nomAffiche: FormatsDuSite.nom(servi: lu.nomAffiche), liens: lu.liensLibelles ?? [],
            courriels: lu.courriels ?? [], telephones: lu.telephones ?? [], sources: lu.sources ?? [],
            comptesDuMemeNom: (lu.comptesDuMemeNom ?? []).map(PersonneDeFiche.init),
            avertissement: lu.avertissement?.nulSiVide, lots: (lu.lots ?? []).map(LotDeFiche.init),
            baux: (lu.baux ?? []).map(BailDeFiche.init), acces: (lu.acces ?? []).compactMap(AccesDeFiche.init),
            aVerifier: (lu.aVerifier ?? []).map(ConstatDuLot.init))
    }
}

extension FicheDeLot {
    init(_ lu: Components.Schemas.FicheLot) {
        // Les fiches ne s'ouvrent qu'à partir de 4.4.0 (porte `fiches`), où le nom servi dit la porte.
        var lot = LotDuCompte(lu.lot, nommeParSaPorte: true)
        // La fiche dit l'étage en entier (« 3ème étage »), comme le site ; Mes lots, « 3ème ».
        lot.etageLibelle = lu.lot.etageLibelleComplet?.nulSiVide ?? lot.etageLibelle
        self.init(
            lot: lot, nom: lu.lot.nomDuLot?.nulSiVide ?? lu.lot.numero, nature: lu.lot.libelleNature?.nulSiVide,
            tantiemes: (lu.lot.quotesParts ?? []).map {
                let part = "\(FormatsDuSite.nombre($0.numerateur)) / \(FormatsDuSite.nombre($0.denominateur))"
                return TextesFiches.tantieme($0.libelle, part)
            },
            explication: lu.lot.explication?.nulSiVide, personnes: (lu.personnes ?? []).map(PersonneDeFiche.init),
            baux: (lu.baux ?? []).map(BailDeFiche.init),
            mandats: (lu.mandats ?? []).map(MandatDeFiche.init),
            acces: (lu.acces ?? []).compactMap(AccesDeFiche.init),
            dossiers: (lu.affaires ?? []).map(DossierDeFiche.init),
            documents: (lu.documents ?? []).map { ElementDate(id: $0.id, titre: $0.titre, date: $0.publieLe) },
            aVerifier: (lu.aVerifier ?? []).map(ConstatDuLot.init))
    }
}

extension CompteDeFiche {
    init(_ lu: Components.Schemas.CompteFiche) {
        self.init(
            id: lu.id, nomAffiche: FormatsDuSite.nom(servi: lu.nomAffiche), courriel: lu.email,
            telephone: lu.telephone?.nulSiVide, societe: lu.societe?.nulSiVide, fonction: lu.fonction?.nulSiVide,
            statut: lu.statut, statutLibelle: lu.statutLibelle?.nulSiVide, roles: lu.rolesLibelles ?? [],
            actif: lu.actif, courrielVerifie: lu.emailVerifie ?? false, fermeLe: lu.compteFermeLe, creeLe: lu.creeLe,
            derniereConnexion: lu.derniereConnexion,
            habite: SituationDeFiche.ligne(lu.batimentNom, lu.etageLibelle),
            proprietaireDeclare: lu.nomProprietaire?.nulSiVide, exclusion: lu.communauteExclusion,
            excluJusquAu: lu.communauteExcluJusquAu)
    }
}

extension PersonneDeFiche {
    init(_ lu: Components.Schemas.PersonneLiee) {
        self.init(
            compte: lu.id, reference: lu.ficheSansCompte?.nulSiVide, nom: lu.nom,
            lien: lu.lienLibelle?.nulSiVide, courriel: lu.courriel?.nulSiVide,
            telephone: lu.telephone?.nulSiVide, sansCompte: lu.id == nil && lu.source?.nulSiVide != nil,
            autresLots: lu.autresLots ?? [])
    }
}

extension LotDeFiche {
    init(_ lu: Components.Schemas.LotDeLaPersonne) {
        self.init(
            id: lu.id, nom: lu.nomDuLot?.nulSiVide ?? lu.numero, type: lu.libelleTypeComplet?.nulSiVide,
            situation: SituationDeFiche.ligne(lu.batimentNom, lu.etageLibelleComplet),
            lien: lu.typeLienLibelle?.nulSiVide, occupants: (lu.occupants ?? []).map(PersonneDeFiche.init),
            coproprietaires: (lu.coproprietaires ?? []).map(PersonneDeFiche.init))
    }
}

extension BailDeFiche {
    init(_ lu: Components.Schemas.BailFiche) {
        self.init(
            id: lu.id, lotId: lu.lotId, lotNom: lu.lotNom?.nulSiVide ?? FormatsDuSite.tiret,
            locataire: PersonneDeFiche(lu.locataire), bailleur: PersonneDeFiche(lu.bailleur),
            statut: lu.statut.brute, entree: lu.dateEntree,
            entreeConnue: lu.dateEntreeConnue ?? true, sortie: lu.dateSortieReelle ?? lu.dateSortiePrevue,
            objets: (lu.objets ?? []).map(ObjetRemis.init), notes: lu.notes?.nulSiVide)
    }
}

extension MandatDeFiche {
    init(_ lu: Components.Schemas.MandatFiche) {
        self.init(
            id: lu.id, lotId: lu.lotId, lotNom: lu.lotNom?.nulSiVide ?? FormatsDuSite.tiret,
            mandataire: PersonneDeFiche(lu.mandataire), bailleur: PersonneDeFiche(lu.bailleur),
            debut: lu.dateDebut, fin: lu.dateFin, actif: lu.actif)
    }
}

extension DelegationDeFiche {
    init(_ lue: Components.Schemas.DelegationFiche) {
        self.init(
            id: lue.id, mandant: PersonneDeFiche(compte: lue.mandantId, nom: lue.mandantNom),
            aidant: PersonneDeFiche(compte: lue.aidantId, nom: lue.aidantNom),
            statut: TablesDelegations.statuts[lue.statut] ?? .brut(ReplisServis.etat),
            debut: lue.dateDebut, fin: lue.dateFin)
    }
}

extension AccesDeFiche {
    /// `nil` pour un type d'accès que l'app ne sait pas nommer (le contrat n'en a que deux).
    init?(_ lu: Components.Schemas.AccesFiche) {
        guard let type = TypeAcces(rawValue: lu.typeAcces) else { return nil }
        self.init(
            acces: AccesDuParc(
                type: type, numero: lu.id, code: lu.code, porteurNom: lu.porteurNom, porteurRang: lu.porteurRang,
                porteurId: lu.porteurId, porteurSansCompte: lu.porteurSansCompte ?? false,
                lotLibelle: lu.lotLibelle, statut: lu.statut.brute, chezLocataire: lu.chezLocataire,
                locataireNom: lu.locataireNom?.nulSiVide,
                perimetreLibelle: lu.perimetreLibelle, parUnPrestataire: lu.prestataireId != nil,
                exceptionCS: lu.exceptionCs ?? false, commentaire: lu.commentaire?.nulSiVide,
                personneExterieure: lu.personneExterieure.map {
                    PersonneExterieure(
                        id: $0.id, fonction: $0.fonction, nom: $0.nom, telephone: $0.telephone, courriel: $0.courriel)
                }, modifieLe: lu.modifieLe,
                modifiePar: lu.modifieParNom?.nulSiVide),
            lotId: lu.lotId, porteurs: (lu.porteurs ?? []).map(PersonneDeFiche.init))
    }
}

extension DossierDeFiche {
    init(_ lu: Components.Schemas.AffaireFiche) {
        let auteur = PersonneDeFiche(lu.auteur)
        self.init(
            id: lu.id, numero: lu.numero, titre: lu.titre, etat: lu.etatLibelle?.nulSiVide, clos: lu.close ?? false,
            lotNom: lu.lotNom?.nulSiVide,
            auteur: auteur.nom.nulSiVide == nil ? lu.auteurNom?.nulSiVide.map { PersonneDeFiche(nom: $0) } : auteur,
            ouvertLe: lu.creeLe, closLe: lu.fermeLe)
    }
}

extension ParticipationDeFiche {
    init(_ lu: Components.Schemas.Participation) {
        let part = { (nombre: Int?, elements: [Components.Schemas.ElementParticipation]?) in
            Part(
                nombre: nombre ?? 0,
                elements: (elements ?? []).map { ElementDate(id: $0.id, titre: $0.titre, date: $0.date) })
        }
        self.init(
            sondages: part(lu.sondagesVotes, lu.sondages), idees: part(lu.idees, lu.listeIdees),
            annonces: part(lu.annonces, lu.listeAnnonces))
    }
}
