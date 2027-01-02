// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Les pièces jointes ouvertes, en fichiers locaux : Coup d'œil (QuickLook) ne lit qu'un
/// fichier sur le disque. Chacune se lit UNE fois par lancement — par la session de son
/// installation (`ServiceCoproFirst.fichierProtege`) — puis se rouvre sans réseau.
///
/// Le fichier s'écrit sous `tmp/pieces/<adresse rendue sûre>/<nom montré>` : deux
/// « devis.pdf » de deux affaires ne s'écrasent pas, et Coup d'œil titre la pièce par
/// son nom lisible. Protégé tant que l'appareil est verrouillé (`Fichiers.ecrire`).
actor PiecesLocales {
    static let partagees = PiecesLocales()

    /// Par copie : lue depuis l'Espace CS, une pièce se relit depuis un dossier, qui la garde (#952).
    private var lues: [Fichiers.Copie: [String: URL]] = [:]

    /// Le fichier local de chaque pièce, dans l'ordre demandé ; lues en parallèle. `garder` : la
    /// page garde ce qu'on y ouvre (`\.gardeHorsLigne`) ; sinon la copie part au lancement suivant.
    func fichiers(
        _ chemins: [String], dans installation: Installation, garder: Bool, service: any ServiceCoproFirst
    ) async throws -> [URL] {
        try await withThrowingTaskGroup(of: (Int, URL).self) { groupe in
            for (rang, chemin) in chemins.enumerated() {
                let cle = Self.cle(chemin, installation)
                let copie = Fichiers.Copie.desPieces(garder: garder)
                if let deja = lues[copie, default: [:]][cle], FileManager.default.fileExists(atPath: deja.path()) {
                    groupe.addTask { (rang, deja) }
                    continue
                }
                groupe.addTask {
                    let donnees = try await service.fichierConsultable(chemin, dans: installation, garder: garder)
                    let fichier = try Fichiers.ecrire(
                        donnees, sous: [cle], nom: Fichiers.nomAffiche(chemin), racine: copie.adresse)
                    return (rang, fichier)
                }
            }
            var urls = [URL?](repeating: nil, count: chemins.count)
            for try await (rang, url) in groupe {
                urls[rang] = url
                lues[.desPieces(garder: garder), default: [:]][Self.cle(chemins[rang], installation)] = url
            }
            return urls.compactMap(\.self)
        }
    }

    /// L'adresse entière (hôte + chemin), rendue sûre pour un nom de dossier : unique et stable.
    private static func cle(_ chemin: String, _ installation: Installation) -> String {
        let adresse = URL(string: chemin, relativeTo: installation.adresse)?.absoluteString ?? chemin
        return Fichiers.nomSur(adresse, defaut: "piece")
    }
}
