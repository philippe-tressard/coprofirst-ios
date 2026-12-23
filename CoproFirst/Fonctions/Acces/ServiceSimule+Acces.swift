// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

#if DEBUG
/// « Mes lots & accès » simulé : les réponses du serveur (`FixturesAcces`, en JSON,
/// confrontées au contrat par `FixturesAccesTests`), lues par le même branchement que
/// le service réel.
extension ServiceSimule: ServiceAcces {
    func mesLots(_ installation: Installation) async throws -> [LotDuCompte] {
        try await Task.sleep(for: .milliseconds(300))
        return try FixturesAcces.lots()
    }

    func monBail(_ installation: Installation) async throws -> BailDuLocataire? {
        try await Task.sleep(for: .milliseconds(200))
        // Le compte simulé n'est locataire que sous `-compte locataire`.
        return DroitsOnglet(profil: profilSimule).locataire ? try FixturesAcces.monBailLu() : nil
    }

    func baux(_ installation: Installation, tous: Bool) async throws -> [Bail] {
        try await Task.sleep(for: .milliseconds(300))
        return try BauxSimules.partage.plancher().servis(par: installation)
    }

    func mesAcces(_ type: TypeAcces, dans installation: Installation) async throws -> [AccesDetenu] {
        try await Task.sleep(for: .milliseconds(300))
        let detenus = try AccesSimules.partage.detenus(type)
        // Une résidence sous le contrat 3.18.0 ne sert ni la personne extérieure ni le geste (#720).
        guard !installation.sert(.personneExterieure) else { return detenus }
        return detenus.map { acces in
            var plancher = acces
            plancher.personneExterieure = nil
            plancher.peutConfier = false
            return plancher
        }
    }

    func accesRecus(_ installation: Installation) async throws -> [AccesDetenu] {
        try await Task.sleep(for: .milliseconds(200))
        return []
    }

    func demander(_ demande: DemandeAcces, dans installation: Installation) async throws {
        try await Task.sleep(for: .milliseconds(450))
        guard let lot = demande.lotId, try FixturesAcces.lots().contains(where: { $0.id == lot }) else {
            // La règle du serveur : un lot qui n'est pas le sien est refusé.
            throw ErreurService.refus(.init(phrase: "Vous n'êtes pas associé à ce lot"))
        }
    }

    func declarer(_ type: TypeAcces, code: String, dans installation: Installation) async throws -> Bool {
        try await Task.sleep(for: .milliseconds(450))
        return try AccesSimules.partage.declarer(type, code: code)
    }

    func signalerPerdu(_ acces: AccesDetenu, dans installation: Installation) async throws {
        try await Task.sleep(for: .milliseconds(300))
        AccesSimules.partage.signalerPerdu(acces)
    }

    func recupererAcces(bail: Int, dans installation: Installation) async throws -> [AccesDetenu] {
        try await Task.sleep(for: .milliseconds(300))
        return try AccesSimules.partage.recuperer(bail: bail)
    }

    func confier(_ acces: AccesDetenu, a saisie: SaisiePersonneExterieure, dans installation: Installation)
        async throws {
        try await Task.sleep(for: .milliseconds(400))
        try AccesSimules.partage.confier(acces, a: saisie, porteOuverte: installation.sert(.personneExterieure))
    }

    func reprendre(_ acces: AccesDetenu, dans installation: Installation) async throws {
        try await Task.sleep(for: .milliseconds(300))
        try AccesSimules.partage.reprendre(acces, porteOuverte: installation.sert(.personneExterieure))
    }
}

/// Les accès simulés, lus des réponses du serveur (`FixturesAcces`) puis changés par
/// les gestes (déclarer, signaler perdu).
final class AccesSimules: @unchecked Sendable {
    static let partage = AccesSimules()
    private let verrou = NSLock()
    private var parType: [TypeAcces: [AccesDetenu]] = [:]

    func detenus(_ type: TypeAcces) throws -> [AccesDetenu] {
        try verrou.withLock {
            if parType[type] == nil { parType[type] = try FixturesAcces.detenus(type) }
            return parType[type] ?? []
        }
    }

    func declarer(_ type: TypeAcces, code: String) throws -> Bool {
        _ = try detenus(.vigik)
        _ = try detenus(.telecommande)
        return try verrou.withLock {
            let tous = parType.values.flatMap { $0 }
            if tous.contains(where: { $0.code == code }) {
                let nom = type == .vigik ? "Vigik" : "Télécommande"
                throw ErreurService.refus(.init(phrase: "\(nom) déjà enregistré sur votre compte"))
            }
            let id = (tous.map(\.id).max() ?? 0) + 1
            parType[type, default: []].append(AccesDetenu(id: id, code: code, statut: "actif", type: type.rawValue))
            return code.hasPrefix("IMPORT")
        }
    }

    func signalerPerdu(_ acces: AccesDetenu) {
        changer(acces) { marque in
            marque.statut = "perdu"
            // Perdu, il n'est en main de personne : le serveur efface la fiche (#720).
            marque.personneExterieure = nil
        }
    }

    /// La remise du serveur (`utils/acces_personne_exterieure.remettre`) : la route au-dessus du
    /// plancher (404 sous sa porte), le droit servi (403), un accès qu'on a en main (422).
    func confier(_ acces: AccesDetenu, a saisie: SaisiePersonneExterieure, porteOuverte: Bool) throws {
        let lu = try existant(acces, porteOuverte: porteOuverte)
        if lu.statut == "perdu" { throw ErreurService.refus(.init(phrase: "Un badge perdu n'est en main de personne")) }
        if lu.chezLocataire == true {
            throw ErreurService.refus(.init(phrase: "Ce badge est chez le locataire : le reprendre d'abord"))
        }
        let envoyee = saisie.envoyee
        guard !saisie.incomplete else { throw ErreurService.inattendue(422) }
        let numero = lu.personneExterieure?.id ?? (lu.id + 900)
        changer(acces) {
            $0.personneExterieure = PersonneExterieure(
                id: numero, fonction: envoyee.fonction, nom: envoyee.nom, telephone: envoyee.telephone,
                courriel: envoyee.courriel)
        }
    }

    /// « Tout récupérer » : les accès du bail reviennent au bailleur (`chez_locataire` retombe) — la
    /// vue par locataire doit les voir partir (#722). Rend ceux qui sont revenus.
    func recuperer(bail: Int) throws -> [AccesDetenu] {
        let rendus = try (detenus(.vigik) + detenus(.telecommande)).filter { $0.bailId == bail }
        for acces in rendus {
            changer(acces) {
                $0.chezLocataire = false
                $0.bailId = nil
            }
        }
        return rendus
    }

    /// Ceux d'un bail et ceux du lot, tels que « …/acces-des-baux » les sert sous lui (#756).
    func sousLeBail(_ bail: Bail) throws -> [AccesDuBail] {
        try (detenus(.vigik) + detenus(.telecommande)).filter { $0.lotId == bail.lotId || $0.bailId == bail.id }.map {
            AccesDuBail(
                numero: $0.id, type: $0.type, code: $0.code, statut: $0.statut, lotId: $0.lotId, lot: $0.lotLibelle,
                chezLocataire: $0.chezLocataire ?? false, bailId: $0.bailId, transferable: $0.statut == "actif",
                recommande: false)
        }
    }

    /// Elle a rendu l'accès : sa fiche s'efface ; sans personne, rien (204 quand même).
    func reprendre(_ acces: AccesDetenu, porteOuverte: Bool) throws {
        _ = try existant(acces, porteOuverte: porteOuverte)
        changer(acces) { $0.personneExterieure = nil }
    }

    private func existant(_ acces: AccesDetenu, porteOuverte: Bool) throws -> AccesDetenu {
        guard porteOuverte else { throw ErreurService.depuisLecture(404) }
        let type = TypeAcces(rawValue: acces.type) ?? .vigik
        guard let lu = try detenus(type).first(where: { $0.id == acces.id }) else {
            throw ErreurService.depuisLecture(404)
        }
        guard lu.peutConfier else {
            throw ErreurService.refus(.init(phrase: "Seuls les copropriétaires du lot confient son badge"))
        }
        return lu
    }

    private func changer(_ acces: AccesDetenu, _ geste: (inout AccesDetenu) -> Void) {
        verrou.withLock {
            for (type, liste) in parType {
                parType[type] = liste.map { lu in
                    var change = lu
                    if lu.id == acces.id, lu.type == acces.type { geste(&change) }
                    return change
                }
            }
        }
    }
}
#endif
