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
    let francais =
        "Les pages et les onglets que vous ouvrez sont rattachés à votre compte : l'administration du site "
        + "voit quels écrans servent, qui utilise le site et quels comptes ne viennent plus. Les erreurs, les "
        + "durées d'affichage et les formulaires ouverts ou envoyés sont comptés sans lien avec votre compte. "
        + "Ces statistiques ne contiennent aucune donnée personnelle sensible et ne sont jamais partagées avec "
        + "des tiers. Votre refus arrête toute la collecte tant que vous êtes connecté ; pour effacer ce qui "
        + "est déjà rattaché à votre compte, utilisez le bouton ci-dessous."
    let anglais =
        "The pages and tabs you open are linked to your account: the site's administration sees which screens"
        + " are used, who uses the site and which accounts no longer visit. Errors, display times and forms "
        + "opened or sent are counted without being linked to your account. These statistics contain no "
        + "sensitive personal data and are never shared with third parties. Refusing stops all collection while"
        + " you are signed in; to erase what is already linked to your account, use the button below."
    #expect(TextesDroits.noteStatistiques(dans: .fr) == francais)
    #expect(TextesDroits.noteStatistiques(dans: .en) == anglais)
}
