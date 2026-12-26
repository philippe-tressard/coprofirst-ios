// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Une affaire dans la liste : date, nombre de suites (coprofirst#3853), titre, aperçu sur trois
/// lignes, statut, qui la lit (#129), lieu, messages et épingle (#701). Une affaire urgente porte un liseré rouge à gauche ; une archivée
/// s'atténue (« allure d'archive » du site), sans perdre le contraste de son texte.
struct CarteAffaire: View {
    @Environment(\.palette) private var palette
    let affaire: Affaire
    var archive = false
    @Environment(\.dynamicTypeSize) private var tailleTexte

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Aux tailles d'accessibilité, l'en-tête passe en colonne au lieu de se couper.
            let enTete =
                tailleTexte.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
                : AnyLayout(HStackLayout(spacing: 8))
            enTete {
                Text(FormatsDuSite.relatif(affaire.creeLe))
                    .font(.footnote)
                    .foregroundStyle(palette.textMuted)
                if affaire.urgente {
                    Text("Urgent")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(palette.danger)
                }
                // Le nombre de suites, sur la ligne du classement : la gouttière du site, couchée
                // en une ligne au téléphone (coprofirst#3853) — à la teinte de la nature du dossier.
                PastilleSuites(nombre: affaire.suites, teinte: palette[keyPath: teinteDeLaNature])
                // Qui a la main, au bout de cette ligne (#819).
                PastilleDeLaMain(main: affaire.quiALaMain)
                if !tailleTexte.isAccessibilitySize { Spacer(minLength: 0) }
                Text(affaire.numero)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(palette.textMuted)
            }
            Text(affaire.titre)
                .font(.headline)
                .foregroundStyle(palette.text)
            Text(TexteDuSite.apercu(affaire.apercu))
                .font(.subheadline)
                .foregroundStyle(palette.textMuted)
                .lineLimit(3)
            // Aux tailles d'accessibilité, le pied passe en colonne, comme l'en-tête ; sinon ses
            // éléments passent à la ligne au bord de la carte, jamais coupés en syllabes (#701).
            let pied =
                tailleTexte.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
                : AnyLayout(RangeesQuiPassent(espacement: 12))
            pied {
                // L'état dit la main en tête de carte ; ici, seulement chez qui (#819). Une
                // installation qui ne le sert pas garde la pastille d'état.
                if affaire.quiALaMain == nil {
                    PastilleStatut(statut: affaire.statut, libelle: affaire.statutLibelle)
                }
                PastilleDesPrestataires(main: affaire.quiALaMain)
                PastilleLecture(lecture: affaire.lecture)
                EtiquetteLieu(lieu: affaire.lieu)
                if let messages = affaire.messages {
                    Label {
                        Text(FormatsDuSite.nombre(messages)).monospacedDigit()
                    } icon: {
                        Image(systemName: "bubble.left.and.bubble.right")
                    }
                }
                // 📌 La pastille reste sur la carte, sous le bandeau comme dans une recherche (#701).
                if affaire.epingle {
                    Label {
                        Text("Épinglé")
                    } icon: {
                        Image(systemName: "pin.fill").foregroundStyle(palette.primary)
                    }
                }
            }
            .font(.footnote)
            .foregroundStyle(palette.textMuted)
            .labelStyle(.titleAndIcon)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .padding(.leading, affaire.urgente && !archive ? 4 : 0)
        .background(palette.surface)
        .overlay(alignment: .leading) {
            if affaire.urgente && !archive {
                palette.danger.frame(width: 4)
            }
        }
        .clipShape(.rect(cornerRadius: Mise.rayon, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Mise.rayon, style: .continuous)
                .strokeBorder(palette.border, lineWidth: 1)
        }
        .allureArchive(archive)
        .contentShape(.rect(cornerRadius: Mise.rayon))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(libelleVocal)
    }

    /// `--nature-fort` du site (`attributsNature`) : la teinte de la nature du dossier, le
    /// primaire à défaut.
    private var teinteDeLaNature: KeyPath<Palette, Color> { NatureAffaire.de(affaire.natures)?.teinte ?? \.primary }

    /// Ce que VoiceOver lit, dans l'ordre utile : l'urgence d'abord.
    private var libelleVocal: Text {
        var morceaux: [String] = []
        if affaire.urgente { morceaux.append(Langue.texte("Urgent")) }
        morceaux.append(affaire.titre)
        morceaux += affaire.quiALaMain?.enClair ?? [affaire.statutLibelle]
        if archive { morceaux.append(Langue.texte("archivée")) }
        morceaux.append(FormatsDuSite.relatif(affaire.creeLe))
        if TextesSuites.aMontrer(affaire.suites) { morceaux.append(TextesSuites.enClair(affaire.suites)) }
        if let lieu = affaire.lieu { morceaux.append(lieu) }
        if let lecture = Lecture.aMontrer(affaire.lecture) { morceaux.append(lecture.enClair()) }
        if let messages = affaire.messages { morceaux.append("\(messages) messages") }
        if affaire.epingle { morceaux.append(Langue.texte("Épinglé")) }
        morceaux.append(TexteDuSite.apercu(affaire.apercu))
        return Text(morceaux.joined(separator: ", "))
    }
}

/// La même carte, en squelette, pendant le chargement.
struct CarteAffaireSquelette: View {
    var body: some View {
        CarteAffaire(affaire: Apercu.affaires[4])
            .redacted(reason: .placeholder)
            .accessibilityHidden(true)
    }
}
