<!--
SPDX-FileCopyrightText: 2026 Philippe TRESSARD
SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
-->

# La fiche du magasin en anglais (depuis la 1.4)

L'app est en français et en anglais depuis #540 : sa fiche l'est aussi, à partir de la
version 1.4. Le français reste la **langue principale** de la fiche ; l'anglais s'y
**ajoute** comme localisation, sur la page iOS et sur la page tvOS.

Mêmes règles que la fiche française ([`confidentialite.md`](confidentialite.md) §9) :

- une phrase se change **ici d'abord**, puis dans App Store Connect ;
- chaque description anglaise est la traduction de la française, à la même version : ce
  que l'une promet, l'autre le promet, et rien de plus ;
- le vocabulaire de copropriété est celui du glossaire du serveur (`Langue/Glossaire.json`)
  et du catalogue de l'app (`Localizable.xcstrings`) — *case*, *co-owners' council*,
  *access fob*, *unit*, *maintenance log*, *arrival sheet* —, jamais retraduit ici : la
  fiche nomme les écrans comme l'app les nomme ;
- `scripts/fiche_magasin.py` et `scripts/verifier-confidentialite.py` jugent ces blocs
  comme les français (photos et documents lus, jamais joints ; relais des notifications ;
  aucun type du manifeste nié), et refusent qu'un bloc manque.

Le sous-titre, les mots-clés et le texte promotionnel de l'iPhone en français n'étaient
saisis que dans App Store Connect ; relevés là le 16/12/2026, ils sont ci-dessous, à côté
de leur traduction. Le sous-titre et le texte promotionnel anglais **traduisent** le
français (choix de Philippe du 16/12/2026 : « la traduction fidèle »).

## Où, dans App Store Connect (Philippe)

| Où | Quoi |
|---|---|
| Distribution › la version **1.4 iOS** (« Préparer la soumission ») › le menu des langues, en haut à droite › *Ajouter une langue* | **Anglais (R.-U.)**, puis **Anglais (É.-U.)** : les deux, avec le même texte (« Quel anglais » plus bas) |
| même page, chacune des deux langues anglaises | *Promotional Text*, *Description*, *Keywords*, *What's New in This Version* : les blocs « iPhone » ci-dessous ; *Support URL* et *Marketing URL* : `https://coprofirst.fr/en/` |
| même page, chacune des deux › captures | les mêmes captures **en anglais** : iPhone, iPad 13 pouces, Apple Watch (SKILL.md, « Captures ») |
| *Informations sur l'app* › chacune des deux | *Name* : `CoproFirst` ; *Subtitle* : le bloc ci-dessous ; *Privacy Policy URL* : la même adresse que le français tant que le site n'a pas sa page anglaise |
| Distribution › la version **1.4 tvOS** › *Ajouter une langue* | les deux mêmes langues ; les blocs « Apple TV » ci-dessous, et les captures tvOS en anglais |
| *Confidentialité de l'app* › *Politique de confidentialité* › chacune des deux › *Politique de confidentialité Apple TV* | le bloc « Apple TV privacy policy » ci-dessous |
| chaque page, langue **française** | la description française de `confidentialite.md` §9 (elle dit désormais les deux langues) et les Nouveautés de SKILL.md |

Les notes de revue ([`notes-revue.md`](notes-revue.md)) n'ont qu'une langue, l'anglais, et
ne dépendent pas de la langue de la fiche.

**Quel anglais : les deux** (décision de Philippe du 12/12/2026) — Anglais (R.-U.) **et**
Anglais (É.-U.), le même texte et les mêmes captures dans les deux. Ce qu'un magasin affiche
quand sa langue n'a pas de fiche n'est pas établi (la page « App Store localizations »
d'Apple, lue le 12/12/2026, ne donne pas la règle de repli) : avec les deux, le magasin
britannique et l'américain ont chacun la leur, sans rien supposer. L'app écrit ses dates et
ses nombres à la britannique (`en-GB`) ; ses textes n'emploient aucune orthographe propre à
un pays, sauf *neighbours*, gardé tel quel — seuls les mots-clés (É.-U.) prennent *neighbors*.
`verifier_publication.py` exige la description anglaise dans **chacun** des deux magasins.

## iPhone, iPad et Apple Watch

*Subtitle* (30 caractères au plus) — en français, « La copropriété, enfin en ordre » :

```text
Co-ownership, finally in order
```

*Promotional Text* (170 caractères au plus) — en français, « Pour votre copropriété :
signalements suivis, documents rangés, carnet d'entretien tenu, voisins informés. L'espace
de votre résidence, dans votre poche. » :

```text
For your co-owned building: faults followed up, documents filed, maintenance log kept, neighbours informed. Your residence, in your pocket.
```

*Keywords* (100 caractères au plus, séparés par des virgules, sans espace) — en français,
`copropriété,syndic,résidence,immeuble,conseil syndical,voisins,signalement,entretien,charges` :

```text
co-ownership,condo,residence,building,neighbours,council,managing agent,syndic,copropriété,France
```

*Description* :

**À accepter par Philippe** : la phrase sur les statistiques de visite a changé avec « Non, anonyme » (#871) ; rien n'est saisi dans App Store Connect.

<!-- description:en -->
```text
CoproFirst is the app of your residence. It connects to your co-owned building's website, installed by the building or hosted for it, and shows each person what concerns them, and nothing more.

• Activity feed: what is happening in your residence, at a glance.
• Cases: report a fault and follow it until it is resolved; view its photos and documents.
• Residence: the maintenance log, the rules, useful information.
• Access: your units, access fobs and remotes.
• Community: small ads between neighbours, ideas, polls.
• Directory, contractors, FAQ and notifications, if your residence turns them on.
• Co-owners' council: the follow-up and approval tools reserved for its members.

In French or in English: the app follows the language of your device, and you can change it in your profile. What your residence and your neighbours publish stays in the language they wrote it in.

To get in: enter your residence's address, scan the QR code on your arrival sheet, or try the demo. Face ID can protect your session.

CoproFirst is free software (AGPL-3.0), with no account at the publisher: your data is kept by your residence.

Privacy. CoproFirst connects to your residence's website, whose address you enter or whose QR code you scan. What you read and write is kept by your residence. One exception, off by default: if your residence turns it on, a “Bug” case and your replies are also sent to the publisher, without your name, so the fault can be fixed. No advertising, no trackers. As on its website, your residence counts the pages viewed for its visit statistics; they are linked to your account only with your consent, and “No, anonymously” counts them without your name. Notifications are read in the app, under the bell. If you agree, a news item your residence marks as urgent is also shown on your device's screen, with the start of its text, which the device reads from your residence: Apple only receives a general sentence.
```
<!-- /description:en -->

*What's New in This Version* (1.5), publiée sans sa première ligne (l'alerte urgente) — la version française est dans SKILL.md :

```text
• News your residence marks as urgent can sound on your iPhone and show the start of its text, if you agree.
• The bell: the title, the labels, then three lines of text; a tap opens what the notice is about.
• Sign in with a passkey in the app, if your residence offers it.
• My units & access: "My record" and its PDF, and "Where my unit is" on the floor plan.
• Leases: tenants can hand back a unit, landlords can remove a tenant without a lease; both can comment on a lease and read its history.
• Leases: a move-out recorded in advance keeps the lease running until that day, and can be cancelled.
• An access fob can be entrusted to someone outside the residence; landlords hand over and take back the fobs of each lease.
• Cases and feed: who is handling it, and the number of follow-ups, on each card.
• Request access: your residence's form opens in the app.
• Co-owners' council: the records of people and units, the leases and a tenant's arrival.
• Profile: say that you have just moved in or bought, if you wish; the co-owners' council prepares your arrival.
• iPhone Duo unfolded: the menu sits under the clock, and the page gets wider.
• Easier to read in very large text and in dark mode, and many fixes.
```

*What's New in This Version* (1.4), publiée :

```text
• CoproFirst now speaks English: the app follows the language of your device, and you can change it in Profile > Language.
• Apple TV: pair the TV of your account from Profile > My TVs.
• A dated case: "Add to my calendar" from the Share menu.
• Community: each section opens with a short description.
• Feed and consumption: days and years are those of Paris, wherever you are.
• Renewals: no contract drops out of the list any more.
• Many fixes.
```

## Apple TV

*Promotional Text* :

```text
Your residence's feed on the big screen: your alerts, the news and the community, at a glance from your living room.
```

*Description* :

<!-- description:tvos:en -->
```text
CoproFirst on Apple TV shows on your television what is happening in your residence, as you see it in the app, and you browse it with the remote: a click opens an item in full.

• Alerts: your unread notifications, the urgent ones in red.
• Feed: emergencies and pinned announcements first, then the cases and the news in a carousel; view the documents too.
• Community: the current poll, the most supported idea, the latest small ad.
• A QR code on each item opens it on your phone.

The Apple TV only reads: you reply, vote and report from the iPhone app or the website.

In French or in English: the Apple TV follows the language of the device.

To pair it: enter your residence's address on the Apple TV, then enter the code it shows from the CoproFirst app on your iPhone (Profile, then "My TVs") or from your profile on the website. You remove it in the same place.

An account in a residence equipped with CoproFirst is required. CoproFirst is free software (AGPL-3.0), with no account at the publisher: your data stays with your residence. No advertising, no trackers.
```
<!-- /description:tvos:en -->

*What's New in This Version* (1.4) :

```text
• CoproFirst on Apple TV now speaks English: it follows the language of your device.
• Browse it with the remote: a click opens an item in full; the bar at the top leads to Alerts, Feed, Community and Settings.
```

### Apple TV privacy policy

Traduction de la « Politique de confidentialité Apple TV » de `confidentialite-apple-tv.md`, à
la même version ; elle dit ce que fait `CoproFirstTV/`.

**À accepter par Philippe** : la phrase sur les statistiques de visite a changé avec « Non, anonyme » (#871) ; rien n'est saisi dans App Store Connect.

```text
CoproFirst on Apple TV — privacy policy

The Apple TV app shows, read-only, what a resident's account sees in their residence: their unread notifications, the residence's feed and the community. It talks directly to the website of the chosen residence (its address, as typed, or the demo); there is no directory of residences. Nothing is sent to the app's publisher.

Pairing. The TV shows an eight-letter code, valid for ten minutes, which you confirm from the iPhone app (Profile > My TVs). The residence then gives the TV a token that can only read this content: nothing can be posted or changed from the TV, and no account is created on it. "Remove" in My TVs, or "Unpair" on the TV, ends the pairing.

What the TV keeps. The residence's address and the pairing token, in the Apple TV's Keychain, without iCloud sync. What it shows is read in memory only and is not stored.

Visit statistics. Like the iPhone app and the website, the residence counts the screens viewed on the TV (the feed, and only the device class "Apple TV", never a device identifier), for its own statistics. They are linked to the paired account only with your consent: “No, anonymously” (Profile > Your rights (GDPR) on the iPhone) counts them without your name.

What the TV does not do: no tracking, no advertising, no audience measurement for the publisher, no in-app purchase, no notification, no measurement or crash-reporting library. The QR codes shown are drawn on the device; they only contain the address of a page of the residence, which asks you to sign in.

The account's data (what you read and write in the residence) is held by the residence, under its own privacy policy. CoproFirst's full policy: https://coprofirst.fr/confidentialite.html — Your rights with the publisher: contact@coprofirst.fr; you may lodge a complaint with the CNIL.
```
