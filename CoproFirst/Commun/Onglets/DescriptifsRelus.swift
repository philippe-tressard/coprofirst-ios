// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

/// Les descriptifs d'onglets du site, RELUS pour l'app (#402) : le seul endroit qui dit
/// lesquels l'app tait, et pourquoi.
///
/// Un descriptif se recopie du site (`Tables…descriptifs`, généré). Quand l'écran de l'app
/// fait moins que celui du site — une ligne `fait` de `Parite/PARITE.md` qui laisse une part
/// « au site » —, son texte peut promettre un geste que l'écran n'offre pas. Chaque descriptif
/// d'un tel onglet est donc classé ici : TU, avec sa raison, ou GARDÉ, sur l'empreinte du
/// texte relu (8 premiers chiffres du SHA-256 du littéral généré). `scripts/verifier-descriptifs.py`
/// refuse un onglet partiel non classé, un texte gardé que le site a changé (à relire), et
/// une ligne qui ne sert plus. Un écran affiche ses descriptifs par `affiches(_:page:)`,
/// jamais la table générée directement.
enum DescriptifsRelus {
    /// `page.onglet` → pourquoi l'app ne l'affiche pas — une raison pour qui relit le code,
    /// jamais affichée : elle ne se traduit pas (`// langue : interne`, #540).
    static let tus: [String: String] = [
        "mon-lot.badges":
            "décrit la page web (« bouton … en haut à droite », un lien de la FAQ)",  // langue : interne
        "mon-lot.telecommandes":
            "décrit la page web (« bouton … en haut à droite », un lien de la FAQ)",  // langue : interne

        "espace-cs.reporting":
            "promet l'export ; l'app le dit sous le suivi (TextesReporting.surLeSite, #358)",  // langue : interne
        "espace-cs.badges":
            "« à tenir à jour et à exporter » ; l'app n'en est que la consultation (#355)",  // langue : interne
        "espace-cs.annonces-hall":
            "promet le PDF à la charte, qui reste au site",  // langue : interne
        "espace-cs.materiel":
            "promet le geste « depuis le QR code de l’étiquette », qui ouvre le site (#926)",  // langue : interne

        "admin.utilisateurs":
            "promet la modification d'un compte, qui reste au site",  // langue : interne
        "admin.maintenance":
            "promet la garde des données (lancer, vérifier, exporter), qui reste au site",  // langue : interne
    ]

    /// `page.onglet` → l'empreinte du texte relu : il ne promet rien de ce qui reste au site.
    static let gardes: [String: String] = [
        "mon-lot.lots": "64afc6d9",
        "mon-lot.location": "1212e8fd",

        "espace-cs.validations": "3da87d9a",
        "espace-cs.annuaire": "7ebef4c5",
        "espace-cs.baux": "76f6ae5b",
        "espace-cs.fiches": "5ada45b9",
        "espace-cs.plan-lots": "dc8ccd73",

        "admin.telemetry": "d6000b57",

        "prestataires.prestataires": "a040ec49",
        "prestataires.contrats": "08cae7de",

        "communaute.sondages": "94c1c1d9",
        "communaute.idees": "91ffc129",
        "communaute.annonces": "64d053fb",
        "communaute.avis": "7e5df8e5",
    ]

    /// Les descriptifs de `page` que l'app affiche : ceux du site, moins les tus.
    static func affiches(_ descriptifs: [String: String], page: String) -> [String: String] {
        descriptifs.filter { tus["\(page).\($0.key)"] == nil }
    }
}
