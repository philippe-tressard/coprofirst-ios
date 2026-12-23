// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Des baux, actifs ou archives, une carte par locataire et l'inventaire de chaque bail
/// (`OngletGestionLocative.svelte`). Écrite une fois pour les deux écrans du site qui l'emploient
/// (#744, coprofirst#3918) : « Gestion locative » de Mes lots & accès, les baux de CE compte, en
/// lecture (coprofirst#2507) ; « Baux » de l'Espace CS, ceux de la résidence, avec les gestes du
/// conseil (`gestes`). Le mode est un paramètre, jamais le rôle de qui regarde — comme le site.
struct ListeDesBaux: View {
    let baux: [Bail]
    /// Les lots que l'écran connaît, pour nommer celui d'un bail ; un lot inconnu ne se nomme pas.
    let lots: [LotDuCompte]
    /// Les gestes du conseil sur un bail (#723) ; `nil` : lecture seule, les gestes restent au site.
    var gestes: GestesDeBail?
    /// L'historique des badges d'un bail, sous son inventaire (#754) ; `nil` : la résidence ne le sert
    /// pas, ou la feuille des accès le montre déjà (Espace CS).
    var historique: (@MainActor (Bail) async throws -> [RemiseAcces])?
    /// Les badges sous chaque bail en cours (#756) ; `nil` : l'écran ne les lit pas.
    var badges: BadgesSousLesBaux?
    @State private var archives = false
    @Environment(\.palette) private var palette

    var body: some View {
        let groupes = GroupesDeBaux.parLocataire(archives ? baux.termines : baux.enCours)
        VStack(alignment: .leading, spacing: 12) {
            Picker("Baux", selection: $archives.animation(.snappy(duration: 0.22))) {
                Text(TextesAcces.bauxActifs(baux.enCours.count)).tag(false)
                Text(TextesAcces.archives(baux.termines.count)).tag(true)
            }
            .pickerStyle(.segmented)
            .sensoryFeedback(.selection, trigger: archives)
            .accessibilityIdentifier("acces.location.sousOnglet")
            if groupes.isEmpty {
                NoteAcces(texte: archives ? TextesAcces.aucunBailTermine : TextesAcces.aucunBailActifPoint)
            } else {
                ForEach(groupes, id: \.cle) { groupe in
                    CarteDeLocataire(groupe: groupe, rendu: .location, accueillir: accueil(groupe.baux[0])) { bail in
                        UnBail(
                            bail: bail, lot: lots.first { $0.id == bail.lotId }, plusieurs: groupe.baux.count > 1,
                            gestes: gestes, historique: historique, badges: badges)
                    }
                }
            }
            Text(
                gestes.map { TextesArrivants.gestesSurLeSite(accesDansLApp: $0.acces != nil) }
                    ?? TextesAcces.gestesLocationSurLeSite
            )
            .font(.footnote)
            .foregroundStyle(palette.textMuted)
            .padding(.top, 4)
        }
    }

    /// Accueillir la personne, au premier de ses baux : le serveur en déduit les autres.
    private func accueil(_ premier: Bail) -> (() -> Void)? {
        guard premier.aAccueillir, let accueillir = gestes?.accueillir else { return nil }
        return { accueillir(premier) }
    }
}

/// Ce que le conseil fait d'un bail : le corriger, ouvrir ses badges (#754), le terminer (#723) — et de sa
/// personne : publier son message de bienvenue (#760).
struct GestesDeBail {
    let corriger: (Bail) -> Void
    /// `nil` : la résidence ne sert pas les badges d'un bail au conseil.
    let acces: ((Bail) -> Void)?
    let terminer: (Bail) -> Void
    /// `nil` : la résidence ne publie pas de message de bienvenue par le conseil.
    var accueillir: ((Bail) -> Void)?
}

/// Un bail en entier, dans la carte de son locataire : statut, dates, notes, inventaire.
private struct UnBail: View {
    let bail: Bail
    let lot: LotDuCompte?
    let plusieurs: Bool
    let gestes: GestesDeBail?
    let historique: (@MainActor (Bail) async throws -> [RemiseAcces])?
    let badges: BadgesSousLesBaux?
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                if let lot {
                    Text(lot.intitule).font(.subheadline.weight(.semibold))
                    PastilleTeinte(
                        libelle: lot.natureLue, badge: "badge-gray",
                        compacte: true)
                }
                if plusieurs {
                    let statut = LibellesAcces.statutBail(bail.statut)
                    PastilleTeinte(libelle: statut.libelle, badge: statut.badge, compacte: true)
                }
            }
            LigneFiche(
                libelle: TextesAcces.entree, valeur: EntreeDuBail.lue(bail.dateEntree, connue: bail.entreeConnue))
            LigneFiche(libelle: TextesAcces.sortiePrevue, valeur: FormatsDuSite.dateCourte(bail.dateSortiePrevue))
            if bail.dateSortieReelle != nil {
                LigneFiche(libelle: TextesAcces.sortieReelle, valeur: FormatsDuSite.dateCourte(bail.dateSortieReelle))
            }
            if let notes = bail.notes, !notes.isEmpty {
                Text(TexteDuSite.riche(notes))
                    .font(.subheadline)
                    .tint(palette.primary)
            }
            if let badges, bail.enCours { BadgesDuBail(bail: bail, sous: badges) }
            Inventaire(objets: bail.objets)
            if let historique { HistoriqueDesBadges { try await historique(bail) } }
            if let gestes { boutons(gestes) }
        }
    }
}

extension UnBail {
    /// Les gestes du bail ; au grand texte, ils passent à la ligne.
    private func boutons(_ gestes: GestesDeBail) -> some View {
        RangeesQuiPassent(espacement: 16) {
            Button { gestes.corriger(bail) } label: { cible(TextesArrivants.corriger) }
                .accessibilityIdentifier("bail.corriger.\(bail.id)")
            if bail.enCours {
                if let acces = gestes.acces {
                    Button { acces(bail) } label: { cible(TextesAccesDuBail.acces) }
                        .accessibilityIdentifier("bail.acces.\(bail.id)")
                }
                Button(role: .destructive) { gestes.terminer(bail) } label: { cible(TextesArrivants.terminer) }
                    .accessibilityIdentifier("bail.terminer.\(bail.id)")
            }
        }
        .font(.subheadline.weight(.semibold))
    }

    private func cible(_ titre: String) -> some View {
        Text(titre).multilineTextAlignment(.leading).frame(minHeight: Mise.cible)
    }
}

/// L'inventaire d'un bail (`InventaireBail.svelte`), en lecture.
private struct Inventaire: View {
    let objets: [ObjetRemis]
    @Environment(\.palette) private var palette

    var body: some View {
        DisclosureGroup {
            if objets.isEmpty {
                Text(TextesAcces.aucunObjet).font(.subheadline).foregroundStyle(palette.textMuted)
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(objets) { objet in ligne(objet) }
                }
                .padding(.top, 6)
            }
        } label: {
            Text(TextesAcces.inventaire(objets.count)).font(.subheadline.weight(.semibold))
        }
        .tint(palette.primary)
    }

    private func ligne(_ objet: ObjetRemis) -> some View {
        let statut = LibellesAcces.statutObjet(objet.statut)
        var details = [Langue.texte("Qté \(FormatsDuSite.nombre(objet.quantite))")]
        if let reference = objet.reference, !reference.isEmpty { details.append(reference) }
        details.append(Langue.texte("Remis le \(FormatsDuSite.date(objet.remisLe))"))
        if objet.renduLe != nil { details.append(Langue.texte("Rendu le \(FormatsDuSite.date(objet.renduLe))")) }
        return VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(LibellesAcces.typeObjet(objet.type)).font(.subheadline)
                Text(objet.libelle).font(.subheadline.weight(.medium)).foregroundStyle(palette.text)
                Spacer(minLength: 0)
                PastilleTeinte(libelle: statut.libelle, badge: statut.badge, compacte: true)
            }
            Text(details.joined(separator: Separateur.point)).font(.caption).foregroundStyle(palette.textMuted)
        }
        .accessibilityElement(children: .combine)
    }
}
