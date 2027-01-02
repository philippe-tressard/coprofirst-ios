// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// La fiche dépliée (`CorpsObjet.svelte`) : chaque exemplaire sorti et ses gestes, ce qui est à
/// sa place et les siens, la note, les photos, qui l'a eu, puis la fiche elle-même (corriger,
/// étiqueter, archiver).
///
/// Le geste attendu est un bouton ; les autres se rangent sous « ⋯ », le menu du système —
/// cinq boutons par ligne ne tiennent pas au téléphone (divergence déclarée, `ux-patterns-ios`).
/// Ce qui ne se défait pas (perdu, introuvable, supprimer) se confirme.
struct CorpsObjet: View {
    let objet: ObjetCommun
    let administrateur: Bool
    let porte: PorteMateriel
    let demander: (DemandeMateriel) -> Void
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(objet.sorties) { sortie in
                LigneDetention(objet: objet, sortie: sortie, demander: demander)
            }
            place
            if let note = objet.note, !note.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text(TextesMateriel.note).styleLibelle()
                    Text(verbatim: note).font(.subheadline).foregroundStyle(palette.text)
                        .accessibilityIdentifier("materiel.objet.\(objet.id).note")
                }
            }
            if !objet.photos.isEmpty {
                PiecesJointesView(
                    pieces: PiecesJointes(urls: objet.photos), installation: porte.installation, format: .compact)
            }
            // Ce qui ne se prête pas n'a pas d'historique de prêt (#927).
            if objet.sePrete { HistoriqueObjet(objet: objet, porte: porte) }
            fiche
        }
    }

    /// Ce qui est à sa place : où, combien, vu quand, et par qui en dernier.
    private var place: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 3) {
                Text(TextesMateriel.range(objet.ouSeRange)).font(.subheadline).foregroundStyle(palette.text)
                Group {
                    if objet.estStock {
                        Text(TextesStock.enStock(objet.quantite))
                    } else if objet.quantite > 1 {
                        Text(TextesMateriel.reste(objet.disponibles, sur: objet.quantite))
                    }
                    if objet.perdus > 0 { Text(TextesMateriel.perdus(objet.perdus)) }
                    if let vuLe = objet.vuLe {
                        Text(TextesMateriel.vu(le: FormatsDuSite.date(vuLe), par: objet.vuParNom))
                    } else {
                        Text(TextesMateriel.ajoute(le: FormatsDuSite.date(objet.creeLe)))
                    }
                    if let derniere = objet.derniere {
                        Text(
                            TextesMateriel.derniere(
                                derniere.nom, FormatsDuSite.date(derniere.renduLe ?? derniere.prisLe)))
                    }
                }
                .font(.footnote)
                .foregroundStyle(palette.textMuted)
            }
            let gestes = objet.gestesDeLaPlace
            if !gestes.isEmpty {
                RangeeDeGestes {
                    if gestes.contains(.prendre) {
                        BoutonGeste(
                            libelle: TextesMateriel.jePrends, objet: objet, nom: "prendre",
                            principal: objet.mien == nil && !objet.enPanne
                        ) { demander(.geste(.prendre(objet: objet.id, de: nil))) }
                    }
                    if gestes.contains(.confier) {
                        BoutonGeste(libelle: TextesMateriel.confier, objet: objet, nom: "confier") {
                            demander(.confier(de: nil))
                        }
                    }
                    if gestes.contains(.consommer) { BoutonConsommer(objet: objet, demander: demander) }
                    if gestes.contains(.reapprovisionner) {
                        // Épuisé, c'est LE geste de la carte.
                        BoutonGeste(
                            libelle: TextesStock.reapprovisionner, objet: objet, nom: "reapprovisionner",
                            principal: !gestes.contains(.consommer)
                        ) { demander(.reapprovisionner) }
                    }
                    // Sans prêt ni stock à offrir, « Vu » est le geste de la rangée, pas une ligne d'un menu.
                    let seul = gestes.first == .vu
                    if seul { BoutonVu(objet: objet, demander: demander) }
                    let autres = gestes.filter { !$0.enBouton && !(seul && $0 == .vu) }
                    if !autres.isEmpty {
                        MenuDeGestes(objet: objet, nom: "plus") {
                            ForEach(autres, id: \.self) { geste in bouton(geste) }
                        }
                    }
                }
            }
        }
    }

    /// Un geste du menu « ⋯ » de la place, nommé pour les tests (`materiel.objet.<id>.<geste>`).
    @ViewBuilder
    private func bouton(_ geste: GesteDePlace) -> some View {
        let identifiant = "materiel.objet.\(objet.id).\(geste.rawValue)"  // langue : interne
        switch geste {
        case .vu:
            Button(TextesMateriel.vu) { demander(.geste(.vu(objet: objet.id))) }
                .accessibilityIdentifier(identifiant)
        case .introuvable:
            Button(TextesMateriel.introuvable, role: .destructive) { demander(.perte(nil)) }
                .accessibilityIdentifier(identifiant)
        case .retrouve:
            Button(TextesMateriel.retrouve) { demander(.geste(.retrouver(objet: objet.id))) }
                .accessibilityIdentifier(identifiant)
        case .panne:
            Button(TextesMateriel.enPanne) { demander(.geste(.panne(objet: objet.id, true))) }
                .accessibilityIdentifier(identifiant)
        case .repare:
            Button(TextesMateriel.repare) { demander(.geste(.panne(objet: objet.id, false))) }
                .accessibilityIdentifier(identifiant)
        case .prendre, .confier, .consommer, .reapprovisionner: EmptyView()
        }
    }

    /// La fiche elle-même : aux Archives, on la restaure — ou on la supprime, l'administration seule.
    private var fiche: some View {
        RangeeDeGestes {
            if objet.archivee {
                BoutonGeste(libelle: TextesMateriel.restaurer, objet: objet, nom: "restaurer") {
                    demander(.archiver(false))
                }
                if administrateur {
                    BoutonGeste(libelle: TextesMateriel.supprimer, objet: objet, nom: "supprimer", danger: true) {
                        demander(.supprimer)
                    }
                }
            } else {
                BoutonGeste(libelle: TextesMateriel.corriger, objet: objet, nom: "corriger") { demander(.corriger) }
                MenuDeGestes(objet: objet, nom: "fiche", libelle: TextesMateriel.gererLaFiche) {
                    Button(TextesMateriel.etiquette) { demander(.etiquette) }
                        .accessibilityIdentifier("materiel.objet.\(objet.id).etiquette")
                    Button(TextesMateriel.archiver) { demander(.archiver(true)) }
                        .accessibilityIdentifier("materiel.objet.\(objet.id).archiver")
                }
            }
        }
        .controlSize(.small)
    }
}

/// Un exemplaire sorti (`LigneDetention.svelte`) : qui l'a, depuis quand, jusqu'à quand, comment
/// le joindre — et « Rendu », le geste attendu.
private struct LigneDetention: View {
    let objet: ObjetCommun
    let sortie: Detention
    let demander: (DemandeMateriel) -> Void
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            FlowCapsules {
                Text(verbatim: detenteur)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(palette.text)
                if sortie.enRetard {
                    PastilleTeinte(libelle: TextesMateriel.enRetard, badge: "badge-red", compacte: true)
                }
            }
            Text(verbatim: detail).font(.footnote).foregroundStyle(palette.textMuted)
            if let numero = sortie.telephone, let lien = LienDeContact.appel(numero) {
                Link(destination: lien) { Label(numero, systemImage: "phone") }
                    .frame(minHeight: Mise.cible, alignment: .leading)
            }
            if let adresse = sortie.courriel, let lien = LienDeContact.courriel(adresse) {
                Link(destination: lien) { Label(adresse, systemImage: "envelope") }
                    .frame(minHeight: Mise.cible, alignment: .leading)
            }
            RangeeDeGestes {
                let nom = "sortie.\(sortie.id)"  // langue : interne
                BoutonGeste(
                    libelle: sortie.moi ? TextesMateriel.jeRends : TextesMateriel.rendu, objet: objet,
                    nom: nom + ".rendre", detenteur: detenteur, principal: objet.sortiePrincipale?.id == sortie.id
                ) { demander(.geste(.rendre(sortie: sortie.id))) }
                // Un menu vide ne s'ouvre sur rien : ce qui ne se prête pas n'a que « Rendu ».
                let autres = objet.gestes(de: sortie).filter { $0 != .rendre }
                if !autres.isEmpty {
                    MenuDeGestes(objet: objet, nom: nom + ".plus", detenteur: detenteur) {
                        ForEach(autres, id: \.self) { bouton($0) }
                    }
                }
            }
        }
        .font(.subheadline)
        .tint(palette.primary)
        .padding(.bottom, 12)
        .overlay(alignment: .bottom) { Divider() }
    }

    private var detenteur: String { sortie.moi ? TextesMateriel.vous : sortie.nomEtFonction }

    /// « depuis le 3 déc. 2026 · retour attendu le 10 déc. 2026 · noté par … ».
    private var detail: String {
        var morceaux = [TextesMateriel.depuis(FormatsDuSite.date(sortie.prisLe))]
        morceaux.append(
            sortie.retourPrevu.map { TextesMateriel.retourAttendu(FormatsDuSite.date($0)) }
                ?? TextesMateriel.gardePermanenteCourt)
        if let auteur = sortie.saisiParNom { morceaux.append(TextesMateriel.notePar(auteur)) }
        return morceaux.joined(separator: Separateur.point)
    }

    @ViewBuilder
    private func bouton(_ geste: GesteDeDetention) -> some View {
        let identifiant = "materiel.objet.\(objet.id).sortie.\(sortie.id).\(geste.rawValue)"  // langue : interne
        switch geste {
        case .prendre:
            Button(TextesMateriel.jeLePrends) { demander(.geste(.prendre(objet: objet.id, de: sortie.id))) }
                .accessibilityIdentifier(identifiant)
        case .confier:
            Button(TextesMateriel.confier) { demander(.confier(de: sortie)) }.accessibilityIdentifier(identifiant)
        case .autreDate:
            Button(TextesMateriel.autreDate) { demander(.autreDate(sortie)) }.accessibilityIdentifier(identifiant)
        case .perdu:
            Button(TextesMateriel.perdu, role: .destructive) { demander(.perte(sortie)) }
                .accessibilityIdentifier(identifiant)
        case .rendre: EmptyView()
        }
    }
}

/// « ⋯ » : les gestes moins courants d'une ligne, dans le menu du système. Une carte en porte plusieurs :
/// chacun a son nom pour VoiceOver (#950).
private struct MenuDeGestes<Contenu: View>: View {
    let objet: ObjetCommun
    let nom: String
    var libelle = TextesMateriel.plusDeGestes
    var detenteur: String?
    @ViewBuilder let contenu: Contenu
    @Environment(\.palette) private var palette
    @Environment(\.gestesFiges) private var fige

    var body: some View {
        Menu {
            contenu
        } label: {
            Image(systemName: "ellipsis")
                .frame(minWidth: Mise.cible, minHeight: 34)
                .contentShape(.rect)
        }
        .buttonStyle(.bordered)
        .tint(palette.primary)
        .disabled(fige)
        .gesteEnLigne()
        .accessibilityLabel(TextesMateriel.geste(libelle, sur: objet.repere, chez: detenteur))
        .accessibilityIdentifier("materiel.objet.\(objet.id).\(nom)")
    }
}

/// « Qui l'a eu » (`HistoriqueObjet.svelte`) : lu à l'ouverture seulement, et relu quand la
/// fiche change sous les yeux (un exemplaire vient d'être rendu).
private struct HistoriqueObjet: View {
    let objet: ObjetCommun
    let porte: PorteMateriel
    @State private var ouvert = false
    @State private var lignes: [Detention]?
    @State private var echec = false
    @Environment(\.palette) private var palette

    private struct Regard: Hashable {
        let ouvert: Bool
        let fiche: ObjetCommun
    }

    var body: some View {
        DisclosureGroup(isExpanded: $ouvert.animation(.snappy)) {
            VStack(alignment: .leading, spacing: 6) {
                if let lignes {
                    if lignes.isEmpty { Text(TextesMateriel.personneEncore) }
                    ForEach(lignes) { ligne in
                        Text(verbatim: ligne.passage)
                    }
                } else if echec {
                    Text(TextesMateriel.historiqueIllisible)
                } else {
                    ProgressView().controlSize(.small)
                }
            }
            .font(.footnote)
            .foregroundStyle(palette.textMuted)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 6)
            .accessibilityIdentifier("materiel.objet.\(objet.id).historique.lignes")
        } label: {
            Text(TextesMateriel.quiLAEu)
                .font(.subheadline.weight(.semibold))
                .depliage(
                    ouvert: ouvert, deplier: TextesMateriel.deplierHistorique,
                    replier: TextesMateriel.replierHistorique)
                .accessibilityIdentifier("materiel.objet.\(objet.id).historique")
        }
        .tint(palette.primary)
        .task(id: Regard(ouvert: ouvert, fiche: objet)) {
            guard ouvert else { return }
            do {
                lignes = try await porte.service.historique(de: objet.id, dans: porte.installation)
                echec = false
            } catch {
                echec = lignes == nil
            }
        }
    }
}

extension Detention {
    /// Un emprunt fini, dans « Qui l'a eu » (`HistoriqueObjet.svelte`, #935) : « Lucie EXEMPLE, du 30 déc. 2026,
    /// 11:05 au 31 déc. 2026, 09:12 », puis « perdu » et qui a enregistré le retour ou la perte — seulement si
    /// c'est un autre que l'emprunteur (`rendu_par_nom` servi ; vide quand le compte n'existe plus).
    var passage: String {
        let periode = TextesMateriel.periode(du: FormatsDuSite.dateHeure(prisLe), au: FormatsDuSite.dateHeure(renduLe))
        var morceaux = [nomEtFonction + ", " + periode]
        if perdu { morceaux.append(TextesMateriel.perduCourt) }
        if let auteur = renduParNom?.nulSiVide, auteur != nom {
            morceaux.append(perdu ? TextesMateriel.notePar(auteur) : TextesMateriel.retourEnregistrePar(auteur))
        }
        return morceaux.joined(separator: Separateur.point)
    }
}
