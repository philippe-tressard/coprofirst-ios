// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// « Nouvel arrivant » (`FormulaireBail.svelte` du site, au conseil, #723) : le locataire qui emménage,
/// sur un ou plusieurs lots — l'appartement, sa cave, son parking. Le serveur décide du bailleur (le seul
/// copropriétaire inscrit du lot, sinon personne) et termine le bail en cours du lot, à la date d'entrée.
struct NouvelArrivantView: View {
    let installation: Installation
    let service: any ServiceArrivants
    let baux: [Bail]
    /// La phrase, et les baux que le serveur vient de créer.
    let fait: (PhraseAvis, [Bail]) -> Void
    @State private var saisie: SaisieArrivant
    @State private var lots: [LotDuCompte]?
    @State private var envoi = false
    @State private var erreur: String?
    @Environment(\.dismiss) private var fermer
    @Environment(\.palette) private var palette

    init(
        installation: Installation, service: any ServiceArrivants, baux: [Bail], prepare: BailAPreparer? = nil,
        fait: @escaping (PhraseAvis, [Bail]) -> Void
    ) {
        self.installation = installation
        self.service = service
        self.baux = baux
        self.fait = fait
        _saisie = State(initialValue: SaisieArrivant(prepare: prepare))
    }

    var body: some View {
        FeuilleDeSaisie(titre: TextesArrivants.nouvelArrivant, erreur: erreur) {
            Section {
                if let lots {
                    ForEach(lots) { lot in ligne(lot) }
                } else {
                    ProgressView().frame(maxWidth: .infinity)
                }
            } header: {
                Text(TextesArrivants.lots)
            } footer: {
                Text(TextesArrivants.remplacement)
            }
            if let compte = saisie.compte { LocataireInscrit(nom: compte.nom) } else { coordonnees }
            Section {
                ChampDateFacultative(
                    libelle: TextesArrivants.dateEntree, connue: $saisie.entreeConnue, date: $saisie.entree,
                    identifiant: "arrivant.entree")
                Toggle(TextesArrivants.sortiePrevue, isOn: $saisie.avecSortiePrevue.animation(.snappy))
                if saisie.avecSortiePrevue {
                    DatePicker(
                        TextesArrivants.sortiePrevue, selection: $saisie.sortiePrevue,
                        in: (saisie.entreeConnue ? saisie.entree : .distantPast)..., displayedComponents: .date)
                }
            } footer: {
                Text(TextesArrivants.aide)
            }
        } barre: {
            BoutonsFeuille(
                envoi: envoi, actif: !saisie.incomplete, identifiant: "arrivant.enregistrer", envoyer: envoyer)
        }
        .disabled(envoi)
        .task { await lireLesLots() }
    }

    private var coordonnees: some View {
        Section(TextesArrivants.locataire) {
            TextField(TextesArrivants.prenom, text: $saisie.prenom)
                .textContentType(.givenName)
                .accessibilityIdentifier("arrivant.prenom")
            TextField(TextesArrivants.nom, text: $saisie.nom)
                .textContentType(.familyName)
                .accessibilityIdentifier("arrivant.nom")
            TextField(TextesArrivants.courriel, text: $saisie.courriel)
                .keyboardType(.emailAddress)
                .textContentType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .accessibilityIdentifier("arrivant.courriel")
            TextField(TextesArrivants.telephone, text: $saisie.telephone)
                .keyboardType(.phonePad)
                .textContentType(.telephoneNumber)
                .accessibilityIdentifier("arrivant.telephone")
        }
    }

    /// Un lot à cocher : son intitulé, et le locataire qu'il remplace quand le lot est loué.
    private func ligne(_ lot: LotDuCompte) -> some View {
        let coche = saisie.lotIds.contains(lot.id)
        let remplace = baux.enPlace(lot: lot.id)
        return LigneACocher(coche: coche, identifiant: "arrivant.lot.\(lot.id)") {
            if coche { saisie.lotIds.remove(lot.id) } else { saisie.lotIds.insert(lot.id) }
        } contenu: {
            VStack(alignment: .leading, spacing: 2) {
                Text(lot.aCocher).foregroundStyle(palette.text)
                if let remplace {
                    Text(TextesArrivants.remplace(remplace.nomLocataire)).font(.footnote)
                        .foregroundStyle(palette.textMuted)
                }
            }
        }
    }

    private func lireLesLots() async {
        do {
            // Le lot d'un bail préparé vient en tête : coché plus bas, il ne se verrait pas.
            let tous = try await service.tousLesLots(installation)
            lots = tous.filter { saisie.lotIds.contains($0.id) } + tous.filter { !saisie.lotIds.contains($0.id) }
        } catch {
            lots = []
            erreur = ErreurService.depuis(error).phrase
        }
    }

    private func envoyer() async {
        guard !saisie.incomplete else {
            erreur = saisie.lotIds.isEmpty ? TextesArrivants.choisirUnLot : TextesArrivants.nomRequis
            return
        }
        envoi = true
        defer { envoi = false }
        do {
            let crees = try await service.enregistrer(saisie, dans: installation)
            fait(PhraseAvis(texte: TextesArrivants.crees(crees.count)), crees)
            fermer()
        } catch {
            withAnimation(.snappy) { erreur = ErreurService.depuis(error).phrase }
        }
    }
}

/// Le locataire qui a un compte : son nom, et pourquoi ses coordonnées ne se saisissent pas.
private struct LocataireInscrit: View {
    let nom: String

    var body: some View {
        Section {
            LabeledContent(TextesArrivants.locataire, value: nom)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("bail.locataire")
        } footer: {
            Text(TextesArrivants.leCompteFaitFoi)
        }
    }
}

/// « Corriger » un bail (`PATCH /bailleur/arrivants/{id}`) : le locataire saisi à la main et sa sortie
/// prévue. Celui d'un compte se lit de son compte, et les notes (du texte riche) restent au site.
struct CorrigerBailView: View {
    let bail: Bail
    /// Ceux de la liste : les autres baux de la même personne prennent ses coordonnées (#754).
    let baux: [Bail]
    let installation: Installation
    let service: any ServiceArrivants
    let fait: (String) -> Void
    @State private var correction: CorrectionBail
    @State private var envoi = false
    @State private var erreur: String?
    @Environment(\.dismiss) private var fermer

    init(
        bail: Bail, baux: [Bail], installation: Installation, service: any ServiceArrivants,
        fait: @escaping (String) -> Void
    ) {
        self.bail = bail
        self.baux = baux
        self.installation = installation
        self.service = service
        self.fait = fait
        _correction = State(initialValue: CorrectionBail(bail))
    }

    var body: some View {
        FeuilleDeSaisie(titre: TextesArrivants.corriger, erreur: erreur) {
            if correction.parUnCompte {
                LocataireInscrit(nom: bail.nomLocataire)
            } else {
                Section {
                    TextField(TextesArrivants.prenom, text: $correction.prenom)
                        .textContentType(.givenName)
                        .accessibilityIdentifier("bail.prenom")
                    TextField(TextesArrivants.nom, text: $correction.nom)
                        .textContentType(.familyName)
                        .accessibilityIdentifier("bail.nom")
                    TextField(TextesArrivants.courriel, text: $correction.courriel)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .accessibilityIdentifier("bail.courriel")
                    TextField(TextesArrivants.telephone, text: $correction.telephone)
                        .keyboardType(.phonePad)
                        .accessibilityIdentifier("bail.telephone")
                } header: {
                    Text(TextesArrivants.locataire)
                } footer: {
                    if !baux.autresDeLaPersonne(que: bail).isEmpty { Text(TextesArrivants.autresBauxSuivent) }
                }
            }
            Section {
                ChampDateFacultative(
                    libelle: TextesArrivants.dateEntree, connue: $correction.entreeConnue, date: $correction.entree,
                    identifiant: "bail.entree")
            } footer: {
                if !bail.entreeConnue, correction.entreeConnue, !baux.autresSansEntree(que: bail).isEmpty {
                    Text(TextesArrivants.memeEntree)
                }
            }
            Section {
                Toggle(TextesArrivants.sortiePrevue, isOn: $correction.avecSortiePrevue.animation(.snappy))
                if correction.avecSortiePrevue {
                    DatePicker(
                        TextesArrivants.sortiePrevue, selection: $correction.sortiePrevue,
                        displayedComponents: .date)
                }
            }
        } barre: {
            BoutonsFeuille(
                envoi: envoi, actif: !correction.incomplete, identifiant: "bail.corriger.enregistrer",
                envoyer: envoyer)
        }
        .disabled(envoi)
    }

    private func envoyer() async {
        guard !correction.incomplete else { return }
        envoi = true
        defer { envoi = false }
        do {
            try await service.corriger(bail, correction, parmi: baux, dans: installation)
            fait(TextesArrivants.corrige)
            fermer()
        } catch {
            withAnimation(.snappy) { erreur = ErreurService.depuis(error).phrase }
        }
    }
}

/// « Terminer » un bail : la date de sortie réelle (aujourd'hui par défaut), puis la confirmation du site —
/// « Confirmer la fin du bail de … ? ». Les accès confiés au locataire sont rendus par le serveur.
struct TerminerBailView: View {
    let bail: Bail
    let installation: Installation
    let service: any ServiceArrivants
    let fait: (String) -> Void
    @State private var sortie = Date.now
    @State private var envoi = false
    @State private var erreur: String?
    @Environment(\.dismiss) private var fermer
    @Environment(\.palette) private var palette

    var body: some View {
        FeuilleDeSaisie(titre: TextesArrivants.terminer, erreur: erreur) {
            Section {
                Text(TextesArrivants.confirmerLaFin(bail.nomLocataire))
                DatePicker(TextesArrivants.dateSortieReelle, selection: $sortie, displayedComponents: .date)
                let jour = FormatsDuSite.jourISO(sortie)
                if installation.sert(.plancher), jour > FormatsDuSite.jourISO(.now) {
                    Text(TextesArrivants.gardeSesBadges(FormatsDuSite.dateCourte(jour)))
                        .font(.footnote)
                        .foregroundStyle(palette.textMuted)
                }
            }
        } barre: {
            BoutonsFeuille(
                envoi: envoi, libelle: TextesArrivants.terminer, identifiant: "bail.terminer.confirmer",
                envoyer: envoyer)
        }
        .disabled(envoi)
    }

    private func envoyer() async {
        envoi = true
        defer { envoi = false }
        do {
            let rendu = try await service.terminer(
                bail: bail.id, le: FormatsDuSite.jourISO(sortie), dans: installation)
            // Une date à venir n'éteint rien aujourd'hui (coprofirst#4132) : on ne dit pas « terminé ».
            fait(rendu.enCours
                ? TextesArrivants.accesGardes(FormatsDuSite.dateCourte(rendu.dateSortieReelle))
                : TextesArrivants.termine)
            fermer()
        } catch {
            withAnimation(.snappy) { erreur = ErreurService.depuis(error).phrase }
        }
    }
}

/// Les textes des arrivants du conseil : ceux du site (`OngletGestionLocative`, `FormulaireBail`) d'abord.
enum TextesArrivants {
    static var nouvelArrivant: String { Langue.texte("Nouvel arrivant") }
    static var prenom: String { Langue.texte("Prénom") }
    static var nom: String { Langue.texte("Nom") }
    static var courriel: String { Langue.texte("Courriel") }
    static var telephone: String { Langue.texte("Téléphone") }
    static var locataire: String { Langue.texte("Locataire") }
    static var dateEntree: String { Langue.texte("Date d'entrée") }
    static var sortiePrevue: String { Langue.texte("Sortie prévue") }
    static var dateSortieReelle: String { Langue.texte("Date de sortie réelle") }
    static var corriger: String { Langue.texte("Corriger") }
    static var terminer: String { Langue.texte("Terminer") }
    static var termine: String { Langue.texte("Bail terminé") }
    static func gardeSesBadges(_ jour: String) -> String {
        Langue.texte("Le locataire garde son lot et ses badges jusqu’au \(jour) inclus.")
    }
    static func accesGardes(_ jour: String) -> String {
        Langue.texte("Sortie enregistrée : accès gardés jusqu’au \(jour) inclus")
    }
    static func remplace(_ nom: String) -> String { Langue.texte("remplace \(nom)") }
    static func confirmerLaFin(_ nom: String) -> String { Langue.texte("Confirmer la fin du bail de \(nom) ?") }
    static func crees(_ n: Int) -> String {
        n > 1 ? Langue.texte("\(String(n)) baux créés") : Langue.texte("Bail créé")
    }
    static var memeEntree: String {
        Langue.texte("Ses autres baux sans date d'entrée prennent la même.")
    }
    static var nomRequis: String { Langue.texte("Renseignez le nom du locataire") }
    static var choisirUnLot: String { Langue.texte("Sélectionnez au moins un lot") }
    // Propres à l'app (la feuille remplace le formulaire de la page).
    static var lots: String { Langue.texte("Lots du locataire") }
    static var remplacement: String {
        Langue.texte("Un lot déjà loué voit son bail en cours se terminer à la date d'entrée du nouvel arrivant.")
    }
    static var aide: String {
        Langue.texte("Si le courriel est celui d'un locataire déjà inscrit, son compte est rattaché tout de suite.")
    }
    static var corrige: String { Langue.texte("Bail corrigé") }
    static var leCompteFaitFoi: String {
        Langue.texte("Ce locataire a un compte : ses coordonnées se lisent de son compte.")
    }
    static var autresBauxSuivent: String {
        Langue.texte("Ses autres baux en cours prennent les mêmes coordonnées.")
    }
    /// Ce qui reste au site sous les baux du conseil : les badges d'un bail se confient par l'app (#754).
    static var gestesSurLeSite: String {
        Langue.texte("""
            Les notes, l'inventaire et la création d'un bail par un copropriétaire se font sur le site \
            de la résidence.
            """)
    }
}
