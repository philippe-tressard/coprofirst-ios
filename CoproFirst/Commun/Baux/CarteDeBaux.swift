// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// La personne à qui un bail lie celui qui regarde : le locataire, vu du bailleur et du conseil ; le
/// propriétaire, vu du locataire (#767).
struct PersonneDuBail: Hashable, Sendable {
    let nom: String
    var courriel: String?
    var telephone: String?
    /// Ce qu'elle est pour qui lit (« Votre propriétaire ») ; `nil` : l'écran le dit déjà.
    var role: String?

    init(nom: String, courriel: String? = nil, telephone: String? = nil, role: String? = nil) {
        self.nom = nom
        self.courriel = courriel
        self.telephone = telephone
        self.role = role
    }

    init(locataire bail: Bail) {
        self.init(nom: bail.nomLocataire, courriel: bail.locataireEmail, telephone: bail.locataireTelephone)
    }
}

/// Une personne et ses baux : son nom et le statut du premier bail, ses coordonnées, puis un rendu par bail.
/// Écrite une fois pour « Gestion locative », les baux du conseil, « Mes lots » du bailleur (#605) et ceux du
/// locataire, par propriétaire (#767), qui groupent par `GroupesDeBaux`.
///
/// Les rendus divergent, et c'est déclaré (`standards/11` §14) : la liste des baux (conseil et bailleur) plie
/// chaque personne (`pli`, coprofirst#4364), « Mes lots » du locataire reste ouvert. `Rendu.location` montre
/// chaque bail en entier, séparé d'un trait, le nom en intitulé ; « Mes lots » du bailleur (`Rendu.bailleur`), une liste de lots
/// dense, préfixe le nom de 👤 et serre la pastille — les rendus livrés avant le lot, gardés tels quels.
struct CarteDeBaux<Un: Identifiable, Detail: View>: View {
    enum Rendu { case location, bailleur }

    let personne: PersonneDuBail
    /// Le statut du premier de ses baux.
    let statut: String
    let baux: [Un]
    let rendu: Rendu
    /// Le geste du conseil qui vise la PERSONNE, sous son nom (#760) ; `nil` : aucun.
    var accueillir: (() -> Void)?
    /// L'identifiant de ce geste, pour les tests.
    var identifiantAccueil = ""
    /// La personne se plie (#906) : son en-tête seul reste lisible ; `nil` : elle est toujours ouverte.
    var pli: PliageDeBaux?
    @ViewBuilder let detail: (Un) -> Detail
    @Environment(\.palette) private var palette

    var body: some View {
        let statut = LibellesAcces.statutBail(statut)
        Carte {
            VStack(alignment: .leading, spacing: rendu == .location ? 12 : 10) {
                if let pli {
                    EnTetePliee(titre: personne.nom, police: .headline, pli: pli) {
                        PastilleTeinte(libelle: statut.libelle, badge: statut.badge)
                    }
                    .accessibilityAddTraits(.isHeader)
                } else {
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 2) {
                            nom(personne.nom)
                            if let role = personne.role {
                                Text(role).font(.subheadline).foregroundStyle(palette.textMuted)
                            }
                        }
                        Spacer(minLength: 8)
                        PastilleTeinte(libelle: statut.libelle, badge: statut.badge, compacte: rendu == .bailleur)
                    }
                }
                if pli?.ouvert ?? true { contenu }
            }
        }
    }

    @ViewBuilder private var contenu: some View {
        CoordonneesView(email: personne.courriel, telephone: personne.telephone)
        if let accueillir {
            Button(action: accueillir) {
                Text(TextesBienvenue.bouton).multilineTextAlignment(.leading).frame(minHeight: Mise.cible)
            }
            .font(.subheadline.weight(.semibold))
            .accessibilityIdentifier(identifiantAccueil)
        }
        ForEach(baux) { bail in
            if rendu == .location { Divider() }
            detail(bail)
        }
    }

    @ViewBuilder private func nom(_ nom: String) -> some View {
        switch rendu {
        case .location:
            Text(nom).font(.headline).foregroundStyle(palette.text).accessibilityAddTraits(.isHeader)
        case .bailleur:
            Text("👤 \(nom)").font(.headline).foregroundStyle(palette.text)
        }
    }
}

extension CarteDeBaux where Un == Bail {
    /// La carte d'un locataire, et le geste qui l'accueille au premier de ses baux.
    init(
        locataire groupe: GroupesDeBaux.Groupe<Bail>, rendu: Rendu, accueillir: (() -> Void)? = nil,
        pli: PliageDeBaux? = nil, @ViewBuilder detail: @escaping (Bail) -> Detail
    ) {
        let premier = groupe.baux[0]
        self.init(
            personne: PersonneDuBail(locataire: premier), statut: premier.statut, baux: groupe.baux, rendu: rendu,
            accueillir: accueillir, identifiantAccueil: "bail.bienvenue.\(premier.id)", pli: pli, detail: detail)
    }
}

/// Un bloc pliable de la liste des baux, une personne ou un de ses lots : son état, ce qui se lit sous son
/// titre, et où le défilement le ramène une fois ouvert.
struct PliageDeBaux {
    let ouvert: Bool
    var precision: String?
    let identifiant: String
    let basculer: () -> Void
}

/// L'en-tête d'un de ces blocs (`EnTeteDepliable`), son identifiant servant aussi d'ancre.
struct EnTetePliee<Etat: View>: View {
    let titre: String
    let police: Font
    let pli: PliageDeBaux
    @ViewBuilder let etat: () -> Etat

    var body: some View {
        EnTeteDepliable(
            titre: titre, precision: pli.precision, police: police, hauteurMinimale: Mise.cible,
            deplie: Binding { pli.ouvert } set: { _ in pli.basculer() }, deplier: TextesBauxEnListe.deplier,
            replier: TextesBauxEnListe.replier, etat: etat
        )
        .accessibilityIdentifier(pli.identifiant)
        .id(pli.identifiant)
    }
}

/// Le regroupement des baux par personne, comme le site le fait (`parCle`) : un bloc par personne, ses lots
/// dedans, dans l'ordre servi.
enum GroupesDeBaux {
    struct Groupe<Un: Hashable>: Hashable {
        let cle: String
        var baux: [Un]
    }

    static func par<Un: Hashable>(_ baux: [Un], cle: (Un) -> String) -> [Groupe<Un>] {
        var groupes: [Groupe<Un>] = []
        for bail in baux {
            let sienne = cle(bail)
            if let i = groupes.firstIndex(where: { $0.cle == sienne }) {
                groupes[i].baux.append(bail)
            } else {
                groupes.append(Groupe(cle: sienne, baux: [bail]))
            }
        }
        return groupes
    }

    static func parLocataire(_ baux: [Bail]) -> [Groupe<Bail>] { par(baux, cle: \.cleLocataire) }
}
