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

    /// La saisie de la fiche servie — pour la corriger (`saisieDePersonne` du site).
    init(_ personne: PersonneExterieure?) {
        fonction = personne?.fonction ?? ""
        nom = personne?.nom ?? ""
        telephone = personne?.telephone ?? ""
        courriel = personne?.courriel ?? ""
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

/// Ce qu'un accès sert au-dessus du plancher pour la personne extérieure (contrat 3.18.0) :
/// `personne_exterieure` et `peut_confier`, relus dans le corps servi (`CorpsServi.garder`)
/// d'`AccesPorteur` (Mes lots & accès) et d'`AccesAdminOut` (le parc du conseil). Une liste à
/// la fois : les numéros des badges et des télécommandes se chevauchent.
struct ConfiablesServis: Sendable {
    private let parId: [Int: Champs]

    /// Le corps d'une liste servie ; `nil`, illisible ou d'une installation antérieure :
    /// aucune personne, aucun geste (défaut fermé).
    init(corps: Data?) {
        let relus = Relecture.auDessusDuPlancher([Champs].self, corps: corps) ?? []
        parId = Dictionary(
            relus.compactMap { lu in lu.id.map { ($0, lu) } }, uniquingKeysWith: { premier, _ in premier })
    }

    /// La personne qui a en main l'accès `id` : une fiche sans fonction ou sans nom n'en est pas une.
    func personne(_ id: Int) -> PersonneExterieure? {
        guard let lue = parId[id]?.personneExterieure, let numero = lue.id,
            let fonction = lue.fonction, !fonction.isEmpty, let nom = lue.nom, !nom.isEmpty
        else { return nil }
        return PersonneExterieure(id: numero, fonction: fonction, nom: nom, telephone: lue.telephone,
                                  courriel: lue.courriel)
    }

    /// Le prédicat du geste, SERVI (`auth/appartenance.peut_confier_badge`) — absent : non.
    func peutConfier(_ id: Int) -> Bool { parId[id]?.peutConfier ?? false }

    /// Les deux champs d'un accès, tous facultatifs (`Relecture`, clés en `snake_case`).
    private struct Champs: Decodable, Sendable {
        let id: Int?
        let personneExterieure: PersonneLue?
        let peutConfier: Bool?
    }

    private struct PersonneLue: Decodable, Sendable {
        let id: Int?
        let fonction: String?
        let nom: String?
        let telephone: String?
        let courriel: String?
    }
}
