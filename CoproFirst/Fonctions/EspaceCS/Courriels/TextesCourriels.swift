// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

/// Les textes des Courriels affaires, écrits une fois : ceux de `OngletCourriels.svelte`
/// (coprofirst v3.61.0) ; la vue et les tests les lisent ici.
enum TextesCourriels {
    static var aucun: String { Langue.texte("Aucun message relevé pour l’instant.") }
    static var sansObjet: String { Langue.texte("(sans objet)") }
    static var rafraichir: String { Langue.texte("Rafraîchir la liste des courriels") }
    static var deplier: String { Langue.texte("Montre l’expéditeur et le motif") }
    static var replier: String { Langue.texte("Replie le message") }

    static func aide(_ limite: Int) -> String {
        let nombre = FormatsDuSite.nombre(limite)
        return Langue.texte("""
            Les \(nombre) derniers messages reçus à l'adresse des dossiers, du plus récent au plus ancien. Un \
            message refusé n'est pas perdu : corrigez ce que le motif indique (le plus souvent le numéro \
            de dossier dans l'objet), puis transférez-le de nouveau.
            """)
    }

    /// « Cabinet Syndic · envoyé le 10/04/2026 14:30 ».
    static func sousTitre(_ message: CourrielReleve) -> String {
        guard let envoye = message.envoyeLe else { return message.expediteur }
        let quand = FormatsDuSite.dateHeureCourte(envoye)
        return "\(message.expediteur)\(Separateur.point)" + Langue.texte("envoyé le \(quand)")
    }

    static func affaire(_ numero: String?) -> String { Langue.texte("Dossier #\(numero ?? "")") }
}
