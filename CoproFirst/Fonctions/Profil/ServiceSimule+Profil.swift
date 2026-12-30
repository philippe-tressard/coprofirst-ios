// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

#if DEBUG
/// Un compte inventé, pour les aperçus, les tests et les captures : aucun nom de
/// personne, aucune requête. Les écritures réussissent ; « refuse » comme mot de
/// passe actuel est refusé, comme le ferait le serveur.
extension ServiceSimule: ServiceProfil {
    func compte(_ installation: Installation) async throws -> Compte {
        try await Task.sleep(for: .milliseconds(350))
        return Compte(
            prenom: "Résident", nom: "Exemple", email: "resident@example.com", telephone: nil, societe: nil,
            fonction: nil, photo: photoSimulee, statut: profilSimule.statut ?? "", roles: profilSimule.roles,
            batimentNom: "A",
            actif: true, creeLe: Date.now.addingTimeInterval(-86_400 * 420),
            derniereConnexion: Date.now.addingTimeInterval(-3_600), preferences: #"{"mon_batiment_mail": true}"#,
            restreindreAMesBatiments: false, nomServi: "Résident EXEMPLE",
            // Ce que le serveur sert : au conseil et à l'administration seuls (coprofirst#4133).
            regleAutresBatimentsMail: profilSimule.estModerateur == true)
    }

    /// Comme le serveur : chaque envoi prend une adresse neuve ; un refus rend sa phrase.
    func changerPhoto(_ jpeg: Data, dans installation: Installation) async throws {
        try await Task.sleep(for: delaiPhoto)
        if photoRefusee {
            throw ErreurService.refus(.init(phrase: "Image trop grande : réduisez ses dimensions puis réessayez."))
        }
        photoSimulee = "/uploads/avatars/\(UUID().uuidString)_photo.jpg"
    }

    func retirerPhoto(dans installation: Installation) async throws {
        try await Task.sleep(for: delaiPhoto)
        if photoRefusee { throw ErreurService.refus(.init(phrase: "La photo n'a pas pu être retirée.")) }
        photoSimulee = nil
    }

    var photoDEssai: Data? {
        photoChoisieDEssai ? PhotoDessinee.jpeg("essai") : nil
    }

    func modifierIdentite(_ saisie: SaisieIdentite, ancienne: String, dans installation: Installation)
        async throws -> Bool {
        try await Task.sleep(for: .milliseconds(300))
        if saisie.changeAdresse(ancienne), saisie.motDePasseActuel == "refuse" {
            throw ErreurService.identifiantsRefuses
        }
        return saisie.changeAdresse(ancienne)
    }

    func changerMotDePasse(actuel: String, nouveau: String, dans installation: Installation) async throws {
        try await Task.sleep(for: .milliseconds(300))
        if actuel == "refuse" { throw ErreurService.refus(.init(phrase: "Mot de passe actuel incorrect.")) }
        // Comme le serveur : le mot de passe choisi, le drapeau du compte tombe (#377).
        profilSimule.motDePasseAChanger = false
    }

    func enregistrerPreferences(_ json: String, restreindre: Bool, dans installation: Installation) async throws {
        try await Task.sleep(for: .milliseconds(250))
    }

    /// Comme le serveur (`choix_a_enregistrer`) : les deux modes s'enregistrent, tout autre
    /// mot est refusé en 400 — « role » compris depuis coprofirst#2615.
    func choisirSaisie(_ mode: String, dans installation: Installation) async throws {
        try await Task.sleep(for: .milliseconds(250))
        guard TablesSaisie.options.contains(where: { $0.code == mode }) else {
            throw ErreurService.refus(.init(phrase: "Valeur invalide pour saisie_affaire"))
        }
        profilSimule.saisieAffaire = mode
    }

    func choisirLangue(_ langue: Langue?, dans installation: Installation) async throws {
        try await Task.sleep(for: .milliseconds(250))
        profilSimule.langue = langue?.rawValue ?? ""
    }

    func refuserTelemetrie(_ refus: Bool, dans installation: Installation) async throws {
        try await Task.sleep(for: .milliseconds(200))
        (profilSimule.refusMesure, profilSimule.mesureADemander) = (refus, false)
        profilSimule.questionMesureAPoser = profilSimule.questionMesureAPoser.map { _ in false }
        // Comme le serveur : répondre au texte d'aujourd'hui lève le « Non » donné à l'ancien.
        profilSimule.mesureMuette = profilSimule.mesureMuette.map { _ in false }
        profilSimule.questionMesureReposee = profilSimule.questionMesureReposee.map { _ in false }
    }

    func reporterQuestionMesure(_ installation: Installation) async throws {
        try await Task.sleep(for: .milliseconds(200))
        reportsDeQuestion += 1
        profilSimule.questionMesureAPoser = profilSimule.questionMesureAPoser.map { _ in false }
        profilSimule.questionMesureReposee = profilSimule.questionMesureReposee.map { _ in false }
    }

    func fermerQuestionMesure(_ installation: Installation) async throws {
        try await Task.sleep(for: .milliseconds(200))
        fermeturesDeQuestion += 1
        if fermetureRefusee { throw ErreurService.injoignable }
        profilSimule.questionMesureAPoser = profilSimule.questionMesureAPoser.map { _ in false }
    }

    func exporterTelemetrie(_ installation: Installation) async throws -> URL {
        try await Task.sleep(for: .milliseconds(250))
        let fichier = Fichiers.Copie.export.adresse
        try Data(#"{"evenements": []}"#.utf8).write(to: fichier, options: .atomic)
        return fichier
    }

    func effacerTelemetrie(_ installation: Installation) async throws {
        try await Task.sleep(for: .milliseconds(200))
    }

    func demandesModification(_ installation: Installation) async throws -> [DemandeModification] {
        try await Task.sleep(for: .milliseconds(300))
        return [
            DemandeModification(
                id: 1, etat: "approuvee", statutSouhaite: "copropriétaire_résident", batimentSouhaite: nil,
                motifRefus: nil, creeLe: Date.now.addingTimeInterval(-86_400 * 300)),
        ]
    }

    func demanderModification(statut: String?, batiment: Int?, motif: String, dans installation: Installation)
        async throws {
        try await Task.sleep(for: .milliseconds(300))
    }

    func batiments(_ installation: Installation) async throws -> [BatimentResidence] {
        try await Task.sleep(for: .milliseconds(200))
        return [BatimentResidence(id: 1, numero: "A"), BatimentResidence(id: 2, numero: "B")]
    }
}
#endif
