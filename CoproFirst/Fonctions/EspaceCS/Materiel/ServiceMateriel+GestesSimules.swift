// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

#if DEBUG
/// Les gestes d'un appui du faux serveur (#910) — `services/materiel/gestes.py` : chacun rend
/// l'objet tel qu'il est devenu, et refuse en 409, avec la phrase du serveur, ce qu'un écran en
/// retard demande encore.
extension ServiceSimule {
    func agir(_ geste: GesteObjet, dans installation: Installation) async throws -> ObjetCommun {
        try await Task.sleep(for: .milliseconds(300))
        let moi = Self.lecteur
        let instant = maintenant
        switch geste {
        case .prendre(let objet, let de):
            return try sortir(objet, de: de, vers: moi, retour: nil)
        case .confier(let objet, let remise):
            return try sortir(
                objet, de: remise.sortie, vers: try await detenteur(remise.a, dans: installation),
                retour: remise.retour)
        case .rendre(let sortie):
            return try changer(try objet(de: sortie)) { fiche, revenus in
                var rendue = try fiche.retirer(sortie)
                rendue.renduLe = instant
                rendue.renduParNom = moi.nom
                revenus.insert(rendue, at: 0)
                fiche.derniere = rendue
            }
        case .retour(let sortie, let retour):
            return try remettre(sortie, au: retour)
        case .vu(let objet):
            return try changer(objet) { fiche, _ in
                fiche.vuLe = instant
                fiche.vuParNom = moi.nom
            }
        case .perdre(let objet, let sortie):
            return try perdre(objet, sortie: sortie)
        case .retrouver(let objet):
            return try changer(objet) { fiche, _ in try fiche.retrouver() }
        case .panne(let objet, let enPanne):
            return try changer(objet) { fiche, _ in try fiche.noter(enPanne: enPanne) }
        case .consommer(let objet):
            return try consommer(objet)
        case .reapprovisionner(let objet, let nombre):
            return try reapprovisionner(objet, nombre: nombre, par: moi.nom)
        }
    }

    /// « Autre date » : le jour attendu d'un exemplaire sorti.
    private func remettre(_ sortie: Int, au retour: RetourAttendu) throws -> ObjetCommun {
        try changer(try objet(de: sortie)) { fiche, _ in
            guard let i = fiche.sorties.firstIndex(where: { $0.id == sortie }) else { throw MaterielSimule.dejaRendu }
            fiche.sorties[i].retourPrevu = retour.jour
            fiche.sorties[i].enRetard = false
        }
    }

    /// Un exemplaire perdu : celui qu'on avait en main (`sortie`), sinon un de ceux à leur place.
    private func perdre(_ objet: Int, sortie: Int?) throws -> ObjetCommun {
        let instant = maintenant
        return try changer(objet) { fiche, revenus in
            guard !fiche.estStock else { throw MaterielSimule.stockNeSeRendPas }
            if let sortie {
                var perdue = try fiche.retirer(sortie)
                perdue.renduLe = instant
                perdue.renduParNom = Self.lecteur.nom
                perdue.perdu = true
                revenus.insert(perdue, at: 0)
                fiche.derniere = perdue
            } else if fiche.disponibles == 0 {
                throw MaterielSimule.plusAucun
            }
            fiche.perdus += 1
        }
    }

    /// Un exemplaire sort : de sa place, ou des mains de qui l'avait (`de`), qui le « rend » alors.
    private func sortir(_ objet: Int, de: Int?, vers detenteur: Detention, retour: RetourAttendu?) throws
        -> ObjetCommun {
        let numero = try modifierSimule(depuis: FixturesMateriel.lus) { magasin in
            magasin.derniereSortie += 1
            return magasin.derniereSortie
        }
        let instant = maintenant
        return try changer(objet) { fiche, revenus in
            guard !fiche.estStock else { throw MaterielSimule.stockNeSeRendPas }
            if let de {
                var passee = try fiche.retirer(de)
                passee.renduLe = instant
                passee.renduParNom = Self.lecteur.nom
                revenus.insert(passee, at: 0)
            } else if fiche.disponibles == 0 {
                throw MaterielSimule.plusAucun
            }
            var sortie = detenteur
            sortie.id = numero
            sortie.prisLe = instant
            sortie.saisiParNom = Self.lecteur.nom
            // Sans rien dire, le retour sous sept jours (`RETOUR_PAR_DEFAUT_JOURS`).
            sortie.retourPrevu = retour.map(\.jour) ?? FormatsDuSite.jourISO(RetourPropose.jour(depuis: instant))
            fiche.sorties.append(sortie)
        }
    }

    private func objet(de sortie: Int) throws -> Int {
        let fiche = try modifierSimule(depuis: FixturesMateriel.lus) { magasin in
            magasin.objets.first { $0.sorties.contains { $0.id == sortie } }
        }
        guard let fiche else { throw MaterielSimule.dejaRendu }
        return fiche.id
    }

    /// Le lecteur de la résidence inventée (`profilSimule`, le compte n° 11).
    private static var lecteur: Detention {
        Detention(id: 0, genre: "compte", nom: "Camille EXEMPLE", moi: true)
    }

    private func detenteur(_ destinataire: RemiseObjet.Destinataire, dans installation: Installation) async throws
        -> Detention {
        // Le numéro vient à la sortie (`sortir`).
        let id = 0
        switch destinataire {
        case .compte(let compte):
            let comptes = try await detenteursPossibles(installation).comptes
            guard let trouve = comptes.first(where: { $0.id == compte }) else { throw ErreurService.inattendue(422) }
            return Detention(id: id, genre: "compte", nom: trouve.nom, moi: compte == profilSimule.idCompte)
        case .prestataire(let prestataire):
            let entreprises = try await detenteursPossibles(installation).prestataires
            guard let trouve = entreprises.first(where: { $0.id == prestataire }) else {
                throw ErreurService.inattendue(422)
            }
            return Detention(id: id, genre: "prestataire", nom: trouve.nom)
        case .exterieur(let saisie):
            let personne = saisie.envoyee
            return Detention(
                id: id, genre: "exterieur", nom: personne.nom, fonction: personne.fonction,
                telephone: personne.telephone, courriel: personne.courriel)
        }
    }
}

extension MaterielSimule {
    static var dejaRendu: ErreurService { conflit("Cet exemplaire est déjà rendu : rafraîchissez la page.") }
    static var plusAucun: ErreurService { conflit("Plus aucun exemplaire à sa place : rafraîchissez la page.") }
}

extension ObjetCommun {
    fileprivate mutating func retrouver() throws {
        guard perdus > 0 else {
            throw MaterielSimule.conflit("Aucun exemplaire n'est perdu : rafraîchissez la page.")
        }
        perdus -= 1
    }

    fileprivate mutating func retirer(_ sortie: Int) throws -> Detention {
        guard let i = sorties.firstIndex(where: { $0.id == sortie }) else { throw MaterielSimule.dejaRendu }
        return sorties.remove(at: i)
    }
}
#endif
