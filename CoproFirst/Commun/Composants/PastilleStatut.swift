// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Le statut d'une affaire, en pastille (`BadgeEtatAffaire` du site) : la teinte du
/// site par son CODE (`StatutsAffaire`, généré depuis tickets.ts ; la classe `badge-*` y
/// désigne la couleur d'état de la charte — une teinte, pas une règle), le libellé EN
/// CLAIR, que l'appelant tient du serveur (`statut_libelle`, `libelle_statut`, ou
/// `StatutsAffaire.libelle(_:servi:dans:)`, #127, #105). Le cas particulier de `PastilleTeinte`.
struct PastilleStatut: View {
    let statut: String
    let libelle: String
    /// Plus petite : au pied de la gouttière, comme sur le site.
    var compacte = false

    init(statut: String, libelle: String, compacte: Bool = false) {
        self.statut = statut
        self.libelle = libelle
        self.compacte = compacte
    }

    init(_ etat: EtatServi) {
        self.init(statut: etat.code, libelle: etat.libelle)
    }

    var body: some View {
        PastilleTeinte(
            libelle: libelle, badge: StatutsAffaire.pastilles[statut] ?? "badge-gray", compacte: compacte)
            .accessibilityLabel(Text("Statut : \(libelle)"))
    }
}

/// Le pied de la gouttière du site (#819) : qui a la main, à la teinte de l'état.
struct PastilleDeLaMain: View {
    let main: QuiALaMain?

    var body: some View {
        if let main, let mot = main.capsule {
            PastilleStatut(statut: main.teinte, libelle: mot, compacte: true)
                // La même borne que sa voisine `PastilleSuites` : la gouttière reste en petit.
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .accessibilityLabel(Text("État : \(mot)"))
        }
    }
}

/// Les prestataires qui ont le dossier en main, au pied de la carte, à la place de l'état (#819).
struct PastilleDesPrestataires: View {
    let main: QuiALaMain?

    var body: some View {
        if let main, let noms = main.noms {
            PastilleStatut(statut: main.teinte, libelle: noms)
                .accessibilityLabel(Text("Prestataire : \(noms)"))
        }
    }
}

extension StatutsAffaire {
    /// Un état en clair — LA seule écriture (#127, #105) : tel que le serveur le SERT avec
    /// l'objet (`statut_libelle`, `nouveau_statut_libelle`, `suivi_actualite_libelle`…) ; à
    /// défaut — un état que le serveur ne met pas en clair
    /// avec l'objet (l'ancien état d'une Suite), un geste fait ici —, le libellé que ses
    /// référentiels SERVENT (`statuts[].libelle`, `GET /tickets/referentiels`) ; puis la
    /// phrase de repli, jamais le code (#449). Plus aucune table du site : seule la teinte se génère.
    static func libelle(_ code: String, servi: String?, dans referentiels: ReferentielsAffaires) -> String {
        servi?.nulSiVide ?? referentiels.statuts.first { $0.code == code }?.libelle ?? ReplisServis.etat
    }
}
