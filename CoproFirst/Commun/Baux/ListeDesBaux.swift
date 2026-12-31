// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Des baux, actifs ou archives, une carte par locataire et l'inventaire de chaque bail
/// (`OngletGestionLocative.svelte`). Écrite une fois pour les deux écrans du site qui l'emploient
/// (#744, coprofirst#3918) : « Gestion locative » de Mes lots & accès, les baux de CE compte, dont il
/// remet et reprend les badges (#770) ; « Baux » de l'Espace CS, ceux de la résidence, avec les gestes du
/// conseil (`gestes`). Le mode est un paramètre, jamais le rôle de qui regarde — comme le site.
struct ListeDesBaux: View {
    /// Le sous-onglet du site qui montre les baux terminés (`sous` de `pages.ts`).
    static let archives = "archives"

    /// « Actifs » (`nil`) ou « Archives », tenu par la page : une alerte y mène (#872).
    @Binding var sousOnglet: String?
    /// La recherche et ce qui est ouvert, tenus par la page (#906).
    @Binding var pli: PliDesBaux
    /// Le conseil a les baux de toute la résidence : il les cherche, et lit qui loue (coprofirst#4364).
    var vuParLeConseil = false
    let baux: [Bail]
    /// Les lots que l'écran connaît, pour nommer celui d'un bail ; un lot inconnu ne se nomme pas.
    let lots: [LotDuCompte]
    /// Les gestes du conseil sur un bail (#723) ; `nil` : ils restent au site.
    var gestes: GestesDeBail?
    /// L'historique plié sous chaque bail (#754, #767), badges compris ; il ouvre aussi les baux supprimés.
    var historique: HistoriquesDesBaux?
    /// Les badges de chaque bail en cours, et leurs gestes (#756, #770).
    var badges: BadgesSousLesBaux?
    /// Commenter un bail, et les lots rendus aux Archives (#820) ; `nil` : la résidence ne les sert pas.
    var retours: RetoursDeLots?
    /// « Annuler la sortie » d'un bail en cours (#832) ; `nil` : la résidence ne le sert pas.
    var annulation: AnnulationDeSortie?
    /// Qui s'est suivi sur chaque lot, aux Archives du conseil (#887) ; `nil` : la résidence ne le sert pas.
    var successifs: LocatairesSuccessifs?
    @Environment(\.palette) private var palette
    @Environment(\.defilementDePage) private var defilement
    @Environment(\.accessibilityReduceMotion) private var mouvementReduit

    private var archives: Bool { sousOnglet == Self.archives }

    var body: some View {
        let choix = Binding { archives } set: { sousOnglet = $0 ? Self.archives : nil }
        let groupes = GroupesDeBaux.parLocataire(archives ? baux.termines : baux.enCours)
        let trouves = vuParLeConseil ? BauxEnListe.chercher(groupes, lots: lots, pli.recherche) : groupes
        let ouverte = pli.sectionOuverte(trouves)
        VStack(alignment: .leading, spacing: 12) {
            Picker("Baux", selection: choix.animation(.snappy(duration: 0.22))) {
                Text(TextesAcces.bauxActifs(baux.enCours.count)).tag(false)
                Text(TextesAcces.archives(baux.termines.count)).tag(true)
            }
            .pickerStyle(.segmented)
            .sensoryFeedback(.selection, trigger: archives)
            .accessibilityIdentifier("acces.location.sousOnglet")
            if vuParLeConseil {
                ChampRecherche(
                    texte: $pli.recherche, indication: TextesBauxEnListe.indication,
                    identifiant: "acces.location.recherche")
            }
            if trouves.isEmpty {
                NoteAcces(texte: rien(chercheEnVain: !groupes.isEmpty))
                    .accessibilityIdentifier("acces.location.vide")
            } else {
                ForEach(trouves, id: \.cle) { groupe in
                    section(groupe, ouverte: ouverte == groupe.cle, parmi: trouves)
                }
            }
            if archives, let historique {
                BauxSupprimes(historiques: historique, version: baux.map(\.id))
            }
            if archives, let retours { LotsRendus(retours: retours) }
            if archives, let successifs { successifs }
            Text(gestes == nil ? TextesAcces.gestesLocationSurLeSite : TextesArrivants.gestesSurLeSite)
            .font(.footnote)
            .foregroundStyle(palette.textMuted)
            .padding(.top, 4)
        }
        .onChange(of: archives) { pli.autreListe() }
        .onChange(of: trouves.flatMap { $0.baux.map(\.id) }) { _, affiches in pli.garder(affiches) }
    }

    private func rien(chercheEnVain: Bool) -> String {
        if chercheEnVain { return TextesBauxEnListe.aucunResultat }
        return archives ? TextesAcces.aucunBailTermine : TextesAcces.aucunBailActifPoint
    }

    /// Une personne et ses lots, un seul ouvert à chaque étage.
    private func section(_ groupe: BauxEnListe.Groupe, ouverte: Bool, parmi trouves: [BauxEnListe.Groupe])
        -> some View {
        // Un bailleur par lot seulement s'ils diffèrent : sinon la section l'a déjà dit.
        let parLot = vuParLeConseil && BauxEnListe.bailleurs(groupe.baux).count > 1
        let precision = [
            vuParLeConseil ? BauxEnListe.phraseBailleur(groupe.baux) : nil,
            groupe.baux.count > 1 ? TextesBauxEnListe.lots(groupe.baux.count) : nil,
        ]
        .compactMap(\.self).joined(separator: Separateur.point)
        let personne = PliageDeBaux(
            ouvert: ouverte, precision: precision.nulSiVide, identifiant: "acces.location.personne.\(groupe.baux[0].id)"
        ) {
            basculer(versLe: ouverte ? nil : "acces.location.personne.\(groupe.baux[0].id)") {
                pli.basculer(groupe, parmi: trouves)
            }
        }
        return CarteDeBaux(
            locataire: groupe, rendu: .location, accueillir: accueil(groupe.baux[0]), pli: personne
        ) { bail in
            let ouvert = pli.lotOuvert(groupe.baux) == bail.id
            let lot = PliageDeBaux(
                ouvert: ouvert, precision: parLot ? BauxEnListe.phraseBailleur([bail]) : nil,
                identifiant: "acces.location.lot.\(bail.id)"
            ) {
                basculer(versLe: ouvert ? nil : "acces.location.lot.\(bail.id)") {
                    pli.basculerLot(bail.id, parmi: groupe.baux)
                }
            }
            BlocDeBail(
                bail: bail, lot: lots.first { $0.id == bail.lotId }, plusieurs: groupe.baux.count > 1,
                gestes: gestes, historique: historique, badges: badges?.badges.etat.acces(bail.id),
                confies: badges, retours: retours, annulation: annulation, pli: lot
            ) {
                if let badges, bail.enCours { BadgesDuBail(bail: bail, sous: badges) }
            }
        }
    }

    /// Déplie ou replie ; ce qu'on ouvre reste à l'écran, quand le repli du voisin l'en aurait sorti.
    private func basculer(versLe ancre: String?, _ changer: () -> Void) {
        let mouvement: Animation? = mouvementReduit ? nil : .snappy
        withAnimation(mouvement, changer)
        guard let ancre else { return }
        Task { @MainActor in
            do { try await Task.sleep(for: .milliseconds(100)) } catch { return }
            withAnimation(mouvement) { defilement?.scrollTo(ancre) }
        }
    }

    /// Accueillir la personne, au premier de ses baux : le serveur en déduit les autres.
    private func accueil(_ premier: Bail) -> (() -> Void)? {
        guard premier.aAccueillir, let accueillir = gestes?.accueillir else { return nil }
        return { accueillir(premier) }
    }
}

/// Ce que le conseil fait d'un bail : le corriger, le terminer (#723) — et de sa
/// personne : publier son message de bienvenue (#760).
struct GestesDeBail {
    let corriger: (Bail) -> Void
    let terminer: (Bail) -> Void
    let accueillir: (Bail) -> Void
}

/// Un bail en entier, dans la carte de sa personne (`BlocBail.svelte`) : lot, statut, dates, notes, puis ce que
/// l'écran y ajoute (`details` : les badges, les caractéristiques du lot), l'inventaire et l'historique. Un seul
/// bloc pour l'Espace CS, le bailleur et le locataire (#767) : ils ne diffèrent que par ce qu'on y peut faire.
struct BlocDeBail<Details: View>: View {
    let bail: Bail
    let lot: LotDuCompte?
    let plusieurs: Bool
    var gestes: GestesDeBail?
    let historique: HistoriquesDesBaux?
    /// Les badges que `details` affiche : l'historique resté ouvert se relit quand ils bougent.
    var badges: [AccesDuBail]?
    /// Les badges et ce qu'en fait celui qui les tient ; `nil` au locataire : il les lit, sans geste.
    var confies: BadgesSousLesBaux?
    /// Commenter ce bail, et le rendre à qui le loue (#820).
    var retours: RetoursDeLots?
    var annulation: AnnulationDeSortie?
    /// Le lot se plie (#906) ; `nil` : toujours ouvert.
    var pli: PliageDeBaux?
    @ViewBuilder let details: () -> Details
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let pli {
                EnTetePliee(
                    titre: lot?.intitule ?? TextesBauxEnListe.lot, police: .subheadline.weight(.semibold), pli: pli
                ) { pastille }
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    if let lot {
                        Text(lot.intitule).font(.subheadline.weight(.semibold))
                    }
                    pastille
                }
            }
            if pli?.ouvert ?? true { corps }
        }
    }

    @ViewBuilder private var pastille: some View {
        if plusieurs {
            let statut = LibellesAcces.statutBail(bail.statut)
            PastilleTeinte(libelle: statut.libelle, badge: statut.badge, compacte: true)
        }
    }

    @ViewBuilder private var corps: some View {
        LigneFiche(
            libelle: TextesAcces.entree, valeur: EntreeDuBail.lue(bail.dateEntree, connue: bail.entreeConnue))
        LigneFiche(libelle: TextesAcces.sortiePrevue, valeur: FormatsDuSite.dateCourte(bail.dateSortiePrevue))
        if let sortie = bail.dateSortieReelle {
            // Sur un bail en cours, c'est un départ à venir (coprofirst#4132), ce jour compris.
            let jour = FormatsDuSite.dateCourte(sortie)
            LigneFiche(
                libelle: bail.enCours ? TextesAcces.sortieEnregistree : TextesAcces.sortieReelle,
                valeur: bail.enCours ? TextesAcces.jourInclus(jour) : jour)
        }
        if let notes = bail.notes, !notes.isEmpty {
            Text(TexteDuSite.riche(notes))
                .font(.subheadline)
                .tint(palette.primary)
        }
        details()
        Inventaire(objets: bail.objets)
        if let historique {
            HistoriqueSousUnBail(
                bail: bail, historiques: historique, badges: badges,
                commentaires: retours?.etat.commentes[bail.id] ?? 0)
        }
        if let retours { CommenterCeBail(bail: bail.id, lot: lot?.intitule, retours: retours) }
        if let retours, bail.enCours, let lot { RendreCeLot(lot: lot.id, nom: lot.intitule, retours: retours) }
        if gestes != nil || (confies != nil && bail.enCours) || aAnnuler != nil { boutons }
    }
}

extension BlocDeBail {
    private var aAnnuler: AnnulationDeSortie? { bail.sortieAVenir() ? annulation : nil }

    /// Les gestes du bail ; au grand texte, ils passent à la ligne.
    private var boutons: some View {
        RangeesQuiPassent(espacement: 16) {
            if let gestes {
                Button { gestes.corriger(bail) } label: { LibelleDeGeste(titre: TextesArrivants.corriger) }
                    .accessibilityIdentifier("bail.corriger.\(bail.id)")
            }
            if bail.enCours {
                if let confies { BoutonsDesBadges(bail: bail, sous: confies) }
                if let aAnnuler { BoutonAnnulerSortie(bail: bail, annulation: aAnnuler) }
                if let gestes {
                    Button(role: .destructive) { gestes.terminer(bail) } label: {
                        LibelleDeGeste(titre: TextesArrivants.terminer)
                    }
                    .accessibilityIdentifier("bail.terminer.\(bail.id)")
                }
            }
        }
        .font(.subheadline.weight(.semibold))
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
            Text(TextesAcces.inventaire(objets.count))
                .font(.subheadline.weight(.semibold))
                .multilineTextAlignment(.leading)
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
