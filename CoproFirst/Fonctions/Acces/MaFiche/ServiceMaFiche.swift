// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// « Ma fiche » (`OngletMaFiche.svelte`, coprofirst#4026, #792) : la fiche du compte de la SESSION, sans ce que le
/// conseil se dit ni les coordonnées des autres, et son PDF. Routes au-dessus du plancher, derrière
/// `VersionContrat.maFiche`. Elle se montre par les vues des fiches du conseil (`ficheDeSoi`), d'où `ServiceFiches`.
protocol ServiceMaFiche: ServiceFiches {
    /// GET /ma-fiche : aucun paramètre.
    func maFiche(_ installation: Installation) async throws -> FicheDePersonne
    /// GET /ma-fiche/pdf : le serveur en accepte 5 par minute — demandé au toucher seul, et gardé.
    func pdfDeMaFiche(_ installation: Installation) async throws -> URL
}
