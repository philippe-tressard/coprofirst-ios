// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// La PERSONNE EXTÉRIEURE qui a en main un badge du lot (#720, coprofirst#3777, contrat
/// 3.18.0) — l'infirmière, le proche, l'artisan venu chez un résident : ni compte ni fiche
/// du carnet. « Aidant » est le compte d'une délégation (glossaire) : à l'écran,
/// « personne extérieure ».
///
/// Lue par le conseil (Espace CS › Badges & télécommandes) et par le copropriétaire du lot
/// (Mes lots & accès) : `PersonneExterieureOut`, servi avec chaque accès. Les règles — lot
/// exigé, une main à la fois, fiche effacée quand le badge change de mains — sont au
/// serveur (`utils/acces_personne_exterieure`) ; l'app ne garde rien d'elle hors de l'écran.
struct PersonneExterieure: Hashable, Sendable {
    let id: Int
    /// Ce qu'elle est pour le résident : « Infirmière », « Fils », « Plombier ».
    var fonction: String
    var nom: String
    var telephone: String?
    var courriel: String?
    /// La fiche d'avant une vente, que ce lecteur ne lit pas (`masquee`, contrat 4.29.0,
    /// coprofirst#4181) : `fonction` et `nom` portent alors le libellé servi, affiché tel quel,
    /// qui n'est le nom de personne — on ne le corrige pas, on confie de nouveau.
    var masquee = false
}

/// Ce qu'on saisit d'elle (`PersonneExterieureBody`) : sa fonction et son nom ; un
/// téléphone, un courriel s'il le faut. Un champ facultatif vide part à `nil` : le PUT
/// remplace la fiche entière, un champ vidé s'efface.
struct SaisiePersonneExterieure: Hashable, Sendable {
    var fonction = ""
    var nom = ""
    var telephone = ""
    var courriel = ""

    init() {}

    /// La saisie de la fiche servie — pour la corriger (`saisieDePersonne` du site). Sans
    /// personne, ou devant une fiche masquée : vierge.
    init(_ personne: PersonneExterieure?) {
        guard let personne, !personne.masquee else { return }
        fonction = personne.fonction
        nom = personne.nom
        telephone = personne.telephone ?? ""
        courriel = personne.courriel ?? ""
    }

    /// Il manque la fonction ou le nom : les deux seuls champs requis (`personneIncomplete`).
    var incomplete: Bool { Self.nettoye(fonction) == nil || Self.nettoye(nom) == nil }

    /// Ce qui part, nettoyé comme le serveur le lit : blancs retirés, vide = rien.
    var envoyee: Envoyee {
        Envoyee(
            fonction: Self.nettoye(fonction) ?? "", nom: Self.nettoye(nom) ?? "",
            telephone: Self.nettoye(telephone), courriel: Self.nettoye(courriel))
    }

    /// Les quatre champs tels qu'ils partent (`PersonneExterieureBody`).
    struct Envoyee: Hashable, Sendable {
        let fonction: String
        let nom: String
        let telephone: String?
        let courriel: String?
    }

    private static func nettoye(_ texte: String) -> String? {
        let net = texte.trimmingCharacters(in: .whitespacesAndNewlines)
        return net.isEmpty ? nil : net
    }
}
