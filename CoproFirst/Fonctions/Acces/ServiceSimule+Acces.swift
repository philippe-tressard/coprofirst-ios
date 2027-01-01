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
        let siens = try FixturesAcces.lots()
        // Le locataire loue aussi une place sans bail, jusqu'à ce qu'il la rende (#820).
        guard DroitsOnglet(profil: profilSimule).locataire else { return siens }
        let rendus = try retours.rendus
        return try siens
            + FixturesAcces.lots(FixturesRetourDeLot.loueSansBail).filter { !rendus.contains($0.id) }
    }

    func baux(_ installation: Installation) async throws -> [Bail] {
        try await Task.sleep(for: .milliseconds(300))
        return try BauxSimules.partage.bailleur()
    }

    func mesAcces(_ type: TypeAcces, dans installation: Installation) async throws -> [AccesDetenu] {
        try await Task.sleep(for: .milliseconds(300))
        return try AccesSimules.partage.detenus(type)
    }

    func accesRecus(_ installation: Installation) async throws -> [AccesDetenu] {
        try await Task.sleep(for: .milliseconds(200))
        return []
    }

    func demander(_ demande: DemandeAcces, dans installation: Installation) async throws {
        try await Task.sleep(for: .milliseconds(450))
        guard let lot = try FixturesAcces.lots().first(where: { $0.id == demande.lotId }) else {
            // La règle du serveur : un lot qui n'est pas le sien est refusé.
            throw ErreurService.refus(.init(phrase: "Vous n'êtes pas associé à ce lot"))
        }
        try recevoirSimulee(demande, lot: lot)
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
        let revenus = try AccesSimules.partage.recuperer(bail: bail)
        try BadgesSimules.partage.noter(revenus, geste: "rendu", bail: bail)
        return revenus
    }

    func confier(_ acces: AccesDetenu, a saisie: SaisiePersonneExterieure, dans installation: Installation)
        async throws {
        try await Task.sleep(for: .milliseconds(400))
        try AccesSimules.partage.confier(acces, a: saisie)
    }

    func reprendre(_ acces: AccesDetenu, dans installation: Installation) async throws {
        try await Task.sleep(for: .milliseconds(300))
        try AccesSimules.partage.reprendre(acces)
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

    /// La remise du serveur (`utils/acces_personne_exterieure.remettre`) : le droit servi (403), un accès qu'on a en main (422).
    func confier(_ acces: AccesDetenu, a saisie: SaisiePersonneExterieure) throws {
        let lu = try existant(acces)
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

    /// Les accès du bail reviennent au bailleur (`chez_locataire` retombe) — ceux que `designes` nomme, tous à
    /// `nil` : la vue par locataire doit les voir partir (#722). Rend ceux qui sont revenus.
    func recuperer(_ designes: BadgesDesignes? = nil, bail: Int) throws -> [AccesDetenu] {
        try tous().filter { $0.bailId == bail && (designes?.contient($0.type, $0.id) ?? true) }
            .map { acces in
                changer(acces) {
                    $0.chezLocataire = false
                    $0.bailId = nil
                }
                var revenu = acces
                revenu.chezLocataire = false
                revenu.bailId = nil
                return revenu
            }
    }

    /// Remis au locataire du bail (#770) : un accès qui ne peut pas partir est refusé, avec la raison du serveur.
    func remettre(_ designes: BadgesDesignes, a bail: Bail) throws -> [AccesDetenu] {
        let choisis = try tous().filter { designes.contient($0.type, $0.id) }
        if let motif = choisis.lazy.compactMap({ AccesDuBail($0, pour: bail).motif }).first {
            throw ErreurService.refus(.init(phrase: motif))
        }
        return choisis.map { acces in
            var parti = acces
            parti.chezLocataire = true
            parti.bailId = bail.id
            changer(acces) { $0 = parti }
            return parti
        }
    }

    /// Tous ses accès, de TOUS ses lots, jugés pour ce bail : « …/baux/{id}/acces » (#770).
    func candidats(pour bail: Bail) throws -> [AccesDuBail] { try tous().map { AccesDuBail($0, pour: bail) } }

    /// Ceux d'un bail et ceux du lot, tels que « …/acces-des-baux » les sert sous lui (#756).
    func sousLeBail(_ bail: Bail) throws -> [AccesDuBail] {
        try candidats(pour: bail).filter { $0.lotId == bail.lotId || $0.bailId == bail.id }
    }

    private func tous() throws -> [AccesDetenu] { try detenus(.vigik) + detenus(.telecommande) }

    /// Elle a rendu l'accès : sa fiche s'efface ; sans personne, rien (204 quand même).
    func reprendre(_ acces: AccesDetenu) throws {
        _ = try existant(acces)
        changer(acces) { $0.personneExterieure = nil }
    }

    private func existant(_ acces: AccesDetenu) throws -> AccesDetenu {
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

extension AccesDuBail {
    /// Le jugement du serveur (`motif_non_transferable`, `recommande`) sur un accès du bailleur ; les baux simulés
    /// portent sur des logements, qui reçoivent Vigik et télécommandes.
    init(_ acces: AccesDetenu, pour bail: Bail) {
        let chez = acces.chezLocataire ?? false
        var motif = acces.statut == "actif" ? nil : "Accès inactif"
        if motif == nil, chez, acces.bailId != bail.id { motif = "Déjà affecté à un autre bail" }
        self.init(
            numero: acces.id, type: acces.type, code: acces.code, statut: acces.statut, lotId: acces.lotId,
            lot: acces.lotLibelle, chezLocataire: chez, bailId: acces.bailId, transferable: motif == nil,
            recommande: motif == nil && !chez && (acces.lotId == nil || acces.lotId == bail.lotId), motif: motif)
    }
}
#endif
