<!--
SPDX-FileCopyrightText: 2026 Philippe TRESSARD
SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
-->

# CLAUDE.md — CoproFirst-iOS

## ⚠️ Socle commun d'abord

Bonnes pratiques valables pour tous les projets : `~/.claude/standards/`
(routage : `~/.claude/CLAUDE.md` §1). Ce fichier ne contient que l'instanciation
CoproFirst-iOS ; les garde-fous non négociables sont dans `~/.claude/projets.json`,
affichés à chaque session. Déclencheurs du projet : `.claude/coprofirst-ios-preflight.md`.

## Stack et état

- **Application iOS native en SwiftUI**, iOS 17 minimum, iPhone et iPad, **français et anglais**
  depuis le 11/12/2026 (#540 : catalogue `CoproFirst/Commun/Texte/Localizable.xcstrings`, porte `Langue`).
  Décision du 01/11/2026 (coprofirst#2460) : native, pas une WebView ; iOS seul.
  **Élargie le 15/11/2026 (#218)** : une cible **Apple TV** (`CoproFirstTV`, tvOS 17),
  **la TV du compte** depuis le 29/11/2026 (#443) — appairée par code depuis Profil › Mes
  TV, à tout profil, elle LIT les alertes, le Fil et la Communauté du compte (jeton de
  portée « tv », coprofirst#3182 ; maquette 5.2, #429) ; l'écran de hall du conseil (portée
  « écran ») est retiré depuis la coupure du serveur (contrat 3.0.0, #464). Elle compile les fichiers de l'app nommément
  dans `project.yml` ; ce qui est propre à iOS s'isole dans son fichier et s'exclut.
  **Et le 16/11/2026 (#226)** : une cible **Apple Watch** (`CoproFirstWatch`, watchOS
  10), la cloche de la dernière résidence ouverte en **lecture seule** (jeton de montre,
  coprofirst#2771), qui sort avec l'app Wear OS équivalente ; même règle de partage.
  **Et le 25/12/2026 (#809)** : l'extension de notification `CoproFirstAvertissement`
  (`project-avertissement.yml`), embarquée dans l'app iPhone : elle lit une alerte ⚡ à son
  arrivée ; ni simulateur ni CI ne la jouent, l'app teste ce qu'elle décide.
- **Projet Xcode généré** par XcodeGen depuis `project.yml` — `CoproFirst.xcodeproj`
  n'est pas versionné : `bash scripts/generer-projet.sh` (qui fige aussi les
  versions des paquets). Ses inclusions permanentes (`include:`) en font partie : les juges le
  lisent ENTIER, par `scripts/projet_entier.py` seul (`verifier-lectures-projet.py`, #675).
- **Client d'API** : `Paquets/ClientAPI`, généré à chaque build par
  `swift-openapi-generator` depuis `openapi.json`, la pièce jointe de la release de
  coprofirst (coprofirst#2456). Les chemins s'entendent sous `/api`.
- **Tout ce qui vient de coprofirst se génère** — contrat, charte, palettes, pages,
  onglets, tables des menus — par `python3 scripts/generer.py`, depuis le
  **plancher** (`scripts/generateurs/_plancher.py`, une version publiée), jamais un
  clone (#34) : un module par domaine dans `scripts/generateurs/`, `_source.py` seul
  lit coprofirst ; une route au-dessus du plancher s'y AJOUTE, déclarée, derrière sa
  porte de version (`AU_DESSUS_DU_PLANCHER`, #286) ; un schéma du plancher n'y gagne que des champs facultatifs, déclaré (`SCHEMAS_COMPLETES`, #764) ; une pièce de BUILD que l'app n'embarque
  pas (le glossaire) se lit à sa version, déclarée (`_plancher.PIECES_AU_DESSUS`, #552) ; une table publiée qui n'y fait qu'AJOUTER, de même (`_plancher.TABLES_AU_DESSUS`, #553) ; une table de build que l'app n'embarque pas, même quand ses valeurs changent (`_plancher.TABLES_DE_BUILD_AU_DESSUS`, #584). Le plancher est la plus ancienne version servie par une
  installation connue (l'app parle à plusieurs versions) — **mesurée** chaque jour
  (`version_contrat` de `_plancher.INSTALLATIONS`, #83) ; il ne monte que sur
  décision, quand toutes l'ont dépassé. La CI et le workflow quotidien « Concordance
  avec CoproFirst » rendent rouge un écart au plancher (API simulée et installation
  sous le plancher comprises) ; une version au-dessus est une information, ticket
  `a-monter` (`scripts/concordance.py`, `scripts/verifier-fixtures.py`, #20).
- **État** : il ne se recopie pas ici — il se lit dans `README.md` (« Écrans
  livrés », « Sortir une version »), `Parite/PARITE.md` (jugé en CI) et les
  issues ouvertes. Signature **au poste** seulement, jamais en CI ; identifiant
  `fr.coprofirst.app` **figé** (contrat : liens universels, APNs) ; compte Apple
  et TestFlight : skill `publication-app-store`.
- **Outillage** : versions épinglées dans `outillage.env` (XcodeGen, SwiftLint, REUSE,
  et le Xcode de la CI) ; Homebrew sur le poste ; ce qui est vérifié par empreinte en CI,
  et ce qui ne l'est pas, se lit dans `outillage.env`.
- **Dépôt** : `philippe-tressard/coprofirst-ios`, public, branche `main`. Qui
  fusionne : champ `fusion` du registre. **Décision du 11/11/2026** (Philippe :
  « tu es plus à même de fusionner et de voir les conséquences ») : je fusionne
  mes PR moi-même — contrôles rejoués au poste, puis fusion automatique
  `--squash` une fois la CI verte, à la règle des apps de magasin
  (`~/.claude/standards/09` §8 bis ; la soumission : #205). Je suis ensuite
  `main` : sa CI après la fusion. `strict` reste désactivé (décision du 15/11/2026), sans
  `update-branch` sauf conflit ; à sa place, à chaque poussée de `main`, « Dépôt à jour »
  rejoue le job « Dépôt » sur chaque PR armée réunie à `main` et DÉSARME celle qui rougirait
  (`scripts/depot_a_jour.py`, qui la prévient même quand le jeton refuse le geste, #574) ; tout job rouge sur `main` ou en passage planifié ouvre aussitôt
  un ticket « CI rouge : <workflow> » par son dernier pas (`scripts/signaler_rouge.py`, #362) ; chaque
  jour, « Santé de main » en ouvre un au-delà de 3 rouges sur 20 poussées (`scripts/sante_main.py`, #353).
  Une fusion ne rejoue pas les jobs macOS que sa PR a jugés verts sur le même arbre (relus à l'API) ; au moindre
  doute tout joue, comme chaque nuit et à chaque `gh run rerun <n>` (`scripts/deja_juge.py`, #856).
  **Contrepartie** : un compte rendu après chaque fusion (ce qui est
  entré, l'état de la CI de `main`, et le dire quand la fusion n'a pas eu sa CI
  verte à elle — annulée, remplacée par la suivante). Philippe oriente par la **priorité** des
  tickets, pas par la fusion. Fusionner n'est pas soumettre : TestFlight externe
  et App Store restent suspendus à la validation du rendu.
  Les commits portent l'adresse *noreply* de GitHub, réglée dans la configuration
  **locale** du clone (l'adresse globale du poste est personnelle).

## Ce qui est propre à ce projet

- **Licence** : AGPL-3.0-or-later **avec une permission additionnelle** (GPL §7)
  qui autorise la distribution par l'App Store et TestFlight —
  `LICENSES/LicenseRef-CoproFirst-AppStore.txt`. Chaque fichier se déclare
  `AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore`. `LICENSE` est la
  réunion des deux textes, réassemblée par `bash scripts/verifier-depot.sh
  --ecrire-licence`, jamais écrite à la main.
- **Le logo** de CoproFirst est intégré (icône, accueil, pastille) sous sa licence
  propre `LicenseRef-CoproFirst-Logo`, élargie à l'app par coprofirst#2474
  (`REUSE.toml`) ; le texte est recopié à l'identique et `scripts/verifier-logo.sh`
  en garde l'identité (`scripts/importer-logo.sh` pour le recopier).
- **Ce dépôt et coprofirst ne partagent que le contrat d'API publié** — jamais du
  code recopié. Couleurs, tailles, ordre des sections, formats : à **générer**
  depuis les sources de coprofirst. Un besoin côté serveur devient un ticket (ou
  un commentaire sur coprofirst#2460), jamais une modification de
  `/Volumes/Data/Dev/5hostachy` depuis ce projet.
- **Installation** : aucun annuaire — démo, adresse saisie, QR, lien universel ;
  l'énumération des installations est interdite (spec `multi-coproprietes.md`
  §4.1 bis de coprofirst).
- **Contrôles** : `bash scripts/verifier-depot.sh` (500 lignes, encodage, modes,
  syntaxe, LICENSE, confidentialité déclarée = code, dépendances = `Package.resolved`,
  et par `scripts/controles-distants.sh` écart au plancher, logo et `reuse lint`,
  chacun sous `scripts/borne.py` : groupe de processus coupé, INCONNU à l'expiration, #293),
  le même au hook pre-commit (armé par `git config core.hooksPath .githooks`), qui joue d'abord SwiftLint à la version de la CI, INCONNU sinon (`scripts/style-avant-commit.sh`, #491), et
  seule étape du job « Dépôt » de la CI (#241) ; au pre-push, les cibles que le lot touche se compilent, tests
  compris, sous le verrou du poste (`scripts/compiler-avant-envoi.sh`, #856 : contournement tracé
  `ENVOI_SANS_COMPILER="<raison>"`) ; le job « Dépôt » est seul juge d'une PR qui ne touche que la documentation ou
  l'outillage déclaré hors build — les jobs macOS y sont sautés (`scripts/hors_build.py`, #486) ; SwiftLint `--strict` et les juges lisent UNE liste des dossiers, `scripts/portee.py` — une cible neuve s'y déclare (#341) ;
  tests `swift test` (ClientAPI) et `bash scripts/tests-simulateur.sh` au
  simulateur — requêtes d'accessibilité expirées au résumé du run (un nouvel essai à
  15 s au moins du pas d'avant, #321), et une relance
  au plus, déclarée, sur les seules causes de `scripts/bilan_tests_ui.py`, ou du passage
  entier, simulateur redémarré, si le runner n'a pas démarré ou si l'app ne s'est jamais lancée,
  même coupé au silence (`scripts/demarrage_runner.py`) (#50, #591) ; en CI, un ou deux tests d'interface
  tombés sans cause du runner se rejouent seuls, une fois, et se consignent — à la 3e chute en 14 jours, le test
  redevient bloquant et se répare (`scripts/rejeu_instable.py`, #856) ;
  un seul passage à la fois sur le poste : le verrou commun du poste d'abord
  (`verrou_poste.py`, qui exclut aussi Gradle, #255), puis celui du script (#108) ;
  le poste gardé éveillé (`caffeinate`), sa veille dite au résumé, un rouge sous veille
  INCONNU (`scripts/veille_poste.py`, #322) ;
  chaque test sous sa limite (`LIMITE_TEST`), et xcodebuild coupé après `SILENCE_MAX` sans
  un mot (`borne.py --silence`) ou, en CI, avant l'échéance du job (`scripts/echeance_job.py`,
  #523) : INCONNU, le dernier test commencé nommé au résumé (#457) ; chaque test d'interface
  arrêté à son premier échec par le principal des paquets (`scripts/verifier-arret-echec.py`, #523) ;
  un passage filtré n'est vert que si CHAQUE filtre a joué (#96, #170), et que si le binaire JOUÉ
  dit l'empreinte des sources (`scripts/empreinte_tests.py`, INCONNU sinon, #328) — et l'app
  JOUÉE aussi, l'app et le runner désinstallés avant chaque passage (skill `swiftui-patterns` §8) ; le résumé
  nomme le système joué et celui de la CI, que `OS_SIMULATEUR=ci` joue au poste (#287).
- **Rejeu avant push : l'exception de `~/.claude/standards/05` §11** (décision de Philippe, 13/12/2026),
  déclarée ici. **Seuil** : la suite complète au simulateur dépasse 30 min au poste (65 min mesurées
  le 13/12/2026, 902 tests), tout ce temps sous le verrou commun. **En local**, avant chaque push :
  `verifier-depot.sh` (le hook), `swift test` du client d'API si le lot y touche, puis
  `bash scripts/tests-simulateur.sh -only-testing:CoproFirstTests` suivi des classes de
  `CoproFirstUITests` touchées par le lot (`-only-testing:CoproFirstUITests/<Classe>`), ce qui compile
  l'app ; si le lot touche la montre ou la TV, les tests de leur cible (`APPAREIL=…`). **Le juge** : le job
  `ios` de `.github/workflows/ci.yml`, check requis « Build, tests, SwiftLint », qui juge la suite
  complète (job `interface`). Aucune fusion sans lui vert sur une tête à jour.
- **Confidentialité** : le manifeste embarqué (`CoproFirst/PrivacyInfo.xcprivacy`), la
  fiche à saisir dans App Store Connect (skill `publication-app-store`,
  `confidentialite.md`) et le code disent la même chose — un envoi, un module, un droit
  ou un paquet neuf se déclare dans les deux, sinon `scripts/verifier-confidentialite.py`
  échoue (#19).
- **Skills du projet** : `swiftui-patterns`, `ux-patterns-ios`,
  `publication-app-store` (`.claude/skills/`).
