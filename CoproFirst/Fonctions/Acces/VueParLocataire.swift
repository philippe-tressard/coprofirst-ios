// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// « 👥 Vue par locataire » (`OngletAcces.svelte`, bailleur seulement) : ce que
/// chaque locataire détient de ses accès, et « ↩ Tout récupérer ».
struct VueParLocataire: View {
    let baux: [Bail]
    let objets: [AccesDetenu]
    let installation: Installation
    let service: any ServiceAcces
    let etat: EtatAcces
    let recharger: () -> Void
    @State private var aRecuperer: GroupeAcces?
    @State private var erreur: String?
    @Environment(\.palette) private var palette

    var body: some View {
        let groupes = GroupeAcces.grouper(baux.filter(\.enCours), objets: objets, dans: installation)
        VStack(alignment: .leading, spacing: 12) {
            Intertitre(titre: TextesAcces.vueParLocataire)
            if let erreur { MessageErreur(texte: erreur) }
            if groupes.isEmpty {
                NoteAcces(texte: TextesAcces.aucunBailActifPoint)
            } else {
                Text(TextesAcces.vueParLocataireIntro).font(.subheadline).foregroundStyle(palette.textMuted)
                ForEach(groupes) { groupe in carte(groupe) }
            }
        }
        .confirmationDialog(
            TextesAcces.toutRecupererQuestion,
            isPresented: Binding(get: { aRecuperer != nil }, set: { if !$0 { aRecuperer = nil } }),
            titleVisibility: .visible, presenting: aRecuperer
        ) { groupe in
            Button(TextesAcces.toutRecuperer) { Task { await recuperer(groupe) } }
                .accessibilityIdentifier("acces.recuperer.confirmer")
            Button(TextesAcces.annuler, role: .cancel) {}
        }
    }

    private func carte(_ groupe: GroupeAcces) -> some View {
        Carte {
            VStack(alignment: .leading, spacing: 10) {
                Text(groupe.nom).font(.headline).foregroundStyle(palette.text)
                CoordonneesView(email: groupe.email, telephone: nil)
                if groupe.objets.isEmpty {
                    PastilleTeinte(libelle: TextesAcces.aucunAccesConfieBadge, badge: "badge-gray", compacte: true)
                } else {
                    HStack {
                        PastilleTeinte(
                            libelle: TextesAcces.accesConfiesCompte(groupe.objets.count), badge: "badge-yellow",
                            compacte: true)
                        Spacer(minLength: 8)
                        Button(TextesAcces.toutRecuperer) { aRecuperer = groupe }
                            .accessibilityIdentifier("acces.recuperer.\(groupe.baux.first?.id ?? 0)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(palette.primary)
                            .frame(minHeight: Mise.cible)
                    }
                    ForEach(groupe.objets) { objet in
                        let statut = LibellesAcces.statutAcces(objet.statut)
                        HStack(spacing: 8) {
                            Text(objet.code).font(.subheadline.monospaced())
                            // Le site abrège ici (« 📡 TC », écrit dans `OngletAcces.svelte`) :
                            // l'app prend le libellé de la table générée.
                            PastilleTeinte(
                                libelle: LibellesAcces.typeAcces(objet.type),
                                badge: objet.type == "vigik" ? "badge-blue" : "badge-purple", compacte: true)
                            PastilleTeinte(libelle: statut.libelle, badge: statut.badge, compacte: true)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }

    private func recuperer(_ groupe: GroupeAcces) async {
        aRecuperer = nil
        do {
            var revenus = 0
            for bail in groupe.baux {
                revenus += try await service.recupererAcces(bail: bail.id, dans: installation).count
            }
            erreur = nil
            etat.avis.dire(TextesAcces.recuperes(revenus))
            recharger()
        } catch {
            erreur = ErreurService.depuis(error).phrase
        }
    }
}

/// Un locataire, ses baux en cours et les objets qui lui sont confiés.
struct GroupeAcces: Identifiable, Hashable {
    let id: String
    let nom: String
    let email: String?
    var baux: [BailDesBadges]
    var objets: [AccesDetenu]

    /// Le groupement du site : courriel normalisé, sinon « prénom|nom » ; les objets
    /// d'un groupe sont ceux que « Tout récupérer » reprend : en main par l'un de ses baux (`BailDesBadges.rend`).
    static func grouper(_ baux: [Bail], objets: [AccesDetenu], dans installation: Installation) -> [GroupeAcces] {
        var groupes: [GroupeAcces] = []
        for bail in baux {
            let email = bail.locataireEmail?.trimmingCharacters(in: .whitespaces).lowercased() ?? ""
            let cle = email.isEmpty ? "\(bail.locatairePrenom ?? "")|\(bail.locataireNom ?? "")" : email
            if let i = groupes.firstIndex(where: { $0.id == cle }) {
                groupes[i].baux.append(BailDesBadges(bail, dans: installation))
            } else {
                groupes.append(
                    GroupeAcces(
                        id: cle, nom: bail.nomLocataire, email: bail.locataireEmail,
                        baux: [BailDesBadges(bail, dans: installation)], objets: []))
            }
        }
        for i in groupes.indices {
            let siens = groupes[i].baux
            groupes[i].objets = objets.filter { objet in
                siens.contains {
                    $0.rend(chezLocataire: objet.chezLocataire ?? false, bail: objet.bailId, lot: objet.lotId)
                }
            }
        }
        return groupes
    }
}
