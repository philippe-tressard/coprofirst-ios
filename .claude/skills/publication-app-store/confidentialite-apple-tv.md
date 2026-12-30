<!--
SPDX-FileCopyrightText: 2026 Philippe TRESSARD
SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
-->

# Confidentialité : l'Apple TV — ses textes du magasin

Annexe de [`confidentialite.md`](confidentialite.md), lue avec elle par
`scripts/verifier-confidentialite.py` comme un seul texte (#611) : mêmes règles — les preuves
(un chemin, le signe ›, un extrait, entre accents graves) sont comparées au code, et une
description du magasin ne nie aucun type de donnée du manifeste.

**Apple TV (*App tvOS* › la version)** — sa page a ses propres textes, saisis par Philippe
le 29/11/2026 pour la première version tvOS (#320) : la TV du compte (#443), sans l'écran
de hall ni le conseil. Même règle que l'iPhone : une phrase se change ici d'abord, et
`verifier-confidentialite.py` juge ce bloc aussi (`fiche_magasin.DESCRIPTIONS`). Texte
promotionnel (il remplace celui de l'iPhone, « dans votre poche ») :

```text
Le Fil de votre résidence sur grand écran : vos alertes, les actualités et la communauté, d'un coup d'œil depuis votre salon.
```

Description :

<!-- description:tvos -->
```text
CoproFirst sur Apple TV affiche sur votre téléviseur ce qui se passe dans votre résidence, tel que vous le voyez dans l'app, et se parcourt à la télécommande : un clic ouvre un élément en entier.

• Alertes : vos notifications non lues, les urgentes en rouge.
• Fil : les urgences et les annonces épinglées en tête, puis les dossiers et les actualités en carrousel ; consultez aussi les documents.
• Communauté : le sondage en cours, l'idée la plus soutenue, la dernière petite annonce.
• Un QR code sur chaque élément l'ouvre sur votre téléphone.

L'Apple TV ne fait que lire : vous répondez, votez et signalez depuis l'app iPhone ou le site.

En français ou en anglais : l'Apple TV suit la langue de l'appareil.

Pour l'appairer : saisissez l'adresse de votre résidence sur l'Apple TV, puis entrez le code affiché depuis l'app CoproFirst sur votre iPhone (Profil, puis « Mes TV ») ou depuis votre profil sur le site. Vous la retirez au même endroit.

Un compte dans une résidence équipée de CoproFirst est nécessaire. CoproFirst est un logiciel libre (AGPL-3.0), sans compte chez l'éditeur : vos données restent chez votre résidence. Aucune publicité, aucun traceur.
```
<!-- /description:tvos -->

### Politique de confidentialité Apple TV

Saisie par Philippe le 30/11/2026 (version tvOS 1.3, #320). L'Apple TV n'ouvre pas
d'adresse : App Store Connect demande le texte lui-même. Il dit ce que fait `CoproFirstTV/`
(son manifeste, `Audience/MesureDeLaTV.swift`, `Appairage/MemoireEcran.swift`,
`Fil/CodeQR.swift`) et concorde avec la section Apple TV de la politique du site
(coprofirst-site#189). « Aucune mesure d'audience pour l'éditeur » : la résidence compte les
écrans vus, l'éditeur rien.

**À accepter par Philippe** : la phrase sur les statistiques de visite a changé avec « Non, anonyme » (#871) ; rien n'est saisi dans App Store Connect.

```text
CoproFirst sur Apple TV — politique de confidentialité

L'application Apple TV affiche, en lecture seule, ce que voit le compte d'un résident dans sa résidence : ses notifications non lues, le fil de la résidence et la communauté. Elle parle directement au site de la résidence choisie (son adresse saisie, ou la démonstration) ; il n'y a pas d'annuaire des résidences. Rien ne part vers l'éditeur de l'application.

Appairage. La TV affiche un code de huit lettres, valable dix minutes, que vous confirmez depuis l'application iPhone (Profil > Mes TV). La résidence remet alors à la TV un jeton qui ne permet que de lire ces contenus : rien ne peut être publié ni modifié depuis la TV, et aucun compte ne s'y crée. « Retirer » dans Mes TV, ou « Désappairer » sur la TV, met fin à l'appairage.

Ce que la TV garde. L'adresse de la résidence et le jeton d'appairage, dans le Trousseau de l'Apple TV, sans synchronisation iCloud. Ce qu'elle affiche est lu en mémoire seulement et n'est pas conservé.

Statistiques de visite. Comme l'application iPhone et le site, la résidence compte les écrans vus sur la TV (le fil, et la seule classe d'appareil « Apple TV », jamais un identifiant de l'appareil), pour ses propres statistiques. Ils ne sont rattachés au compte appairé qu'avec votre accord : « Non, anonyme » (Profil > Vos droits (RGPD) sur l'iPhone) les compte sans votre nom.

Ce que la TV ne fait pas : aucun suivi, aucune publicité, aucune mesure d'audience pour l'éditeur, aucun achat intégré, aucune notification, aucune bibliothèque de mesure ni de rapport de plantage. Les QR codes affichés sont dessinés sur l'appareil ; ils ne contiennent que l'adresse d'une page de la résidence, qui demande une connexion.

Les données du compte (ce que vous lisez et écrivez dans la résidence) sont tenues par la résidence, sous sa propre politique de confidentialité. Politique complète de CoproFirst : https://coprofirst.fr/confidentialite.html — Vos droits auprès de l'éditeur : contact@coprofirst.fr ; réclamation possible auprès de la CNIL.
```
