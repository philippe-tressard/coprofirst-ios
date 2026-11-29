// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import HTTPTypes
import OpenAPIRuntime
import OpenAPIURLSession

/// Un fichier de l'hôte HORS de l'API — une photo de `/uploads/…` qu'un élément du Fil ou une
/// petite annonce cite —, lu par un appareil avec SON jeton (la TV du compte, portée « tv »,
/// coprofirst#3182 : `/auth/verifier-acces` derrière Caddy lit le porteur, `/uploads/{cle}`
/// sur une installation commune aussi).
///
/// Ce n'est pas une route du contrat : le client généré ne l'appelle pas. L'en-tête reste
/// pourtant écrit à UN endroit — la requête passe par l'intercepteur `JetonAppareil`, puis par
/// le transport (`scripts/verifier-jetons.py`, #342). Le jeton ne part que vers l'hôte de
/// l'installation, en HTTPS : un chemin servi qui désignerait un autre hôte est refusé avant
/// tout envoi.
public enum FichierParJeton {
    /// Le chemin désigne un autre hôte que l'installation, ou n'est pas en HTTPS.
    public struct HorsDeLInstallation: Error {}

    /// Le statut servi et le corps (jusqu'à `plafond` octets ; vide hors d'un 200).
    public static func lire(
        _ chemin: String, installation: URL, jeton: JetonMasque,
        transport: any ClientTransport = URLSessionTransport(), plafond: Int
    ) async throws -> (statut: Int, donnees: Data) {
        guard let adresse = URL(string: chemin, relativeTo: installation)?.absoluteURL,
            adresse.scheme == "https", adresse.host() == installation.host(), adresse.port == installation.port,
            var composants = URLComponents(url: adresse, resolvingAgainstBaseURL: false)
        else { throw HorsDeLInstallation() }
        let requete = HTTPRequest(
            method: .get, scheme: composants.scheme, authority: composants.percentEncodedHost,
            path: composants.percentEncodedPath + (composants.percentEncodedQuery.map { "?\($0)" } ?? ""))
        composants.path = ""
        composants.query = nil
        guard let origine = composants.url else { throw HorsDeLInstallation() }
        let (reponse, corps) = try await JetonAppareil(jeton).intercept(
            requete, body: nil, baseURL: origine, operationID: "fichierParJeton"
        ) { requete, corps, base in
            try await transport.send(requete, body: corps, baseURL: base, operationID: "fichierParJeton")
        }
        guard reponse.status == .ok, let corps else { return (reponse.status.code, Data()) }
        return (reponse.status.code, try await Data(collecting: corps, upTo: plafond))
    }
}
