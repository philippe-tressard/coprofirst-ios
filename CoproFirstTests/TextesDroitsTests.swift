// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Testing

@testable import CoproFirst

/// Les textes des droits sont ceux du site, au mot près (#854).
@Test func leTexteDesDroitsEstCeluiDuSiteEnFrancais() {
    let attendu =
        "Conformément au RGPD, vous pouvez exercer vos droits d'accès, de rectification, d'effacement, de "
        + "limitation et d'opposition, et votre droit à la portabilité des données traitées avec votre "
        + "consentement, en écrivant au responsable du traitement à l'adresse indiquée dans la politique de "
        + "confidentialité. Votre accord pour publier un avis se retire à tout moment depuis l'onglet Avis. "
        + "En cas de litige, vous pouvez saisir la CNIL."
    #expect(TextesDroits.droits(dans: .fr) == attendu)
    #expect(TextesDroits.avisDeTraduction(dans: .fr) == nil, "le texte qui fait foi n'a pas d'avis")
}

/// L'anglais accepté (coprofirst#4203), sous l'avis que le français fait foi.
@Test func leTexteDesDroitsSeLitEnAnglaisSousSonAvis() {
    let attendu =
        "Under the GDPR, you can exercise your rights of access, rectification, erasure, restriction and "
        + "objection, and your right to the portability of the data processed with your consent, by writing "
        + "to the data controller at the address given in the privacy policy. You can withdraw your consent "
        + "to the publication of a review at any time from the Feedback tab. In the event of a dispute, you "
        + "can lodge a complaint with the CNIL (the French data protection authority)."
    #expect(TextesDroits.droits(dans: .en) == attendu)
    #expect(
        TextesDroits.avisDeTraduction(dans: .en)
            == "This courtesy translation is provided for information only: the French version is the "
            + "authoritative one.")
}

@Test func laNoteDesStatistiquesSeLitDansLesDeuxLangues() {
    let francais = TextesDroits.noteStatistiques(dans: .fr)
    #expect(francais.hasPrefix("Les pages et les onglets que vous ouvrez sont rattachés à votre compte : "))
    #expect(francais.hasSuffix("utilisez le bouton ci-dessous."))
    let anglais = TextesDroits.noteStatistiques(dans: .en)
    #expect(anglais.hasPrefix("The pages and tabs you open are linked to your account: "))
    #expect(anglais.hasSuffix("use the button below."))
}
