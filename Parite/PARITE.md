<!--
SPDX-FileCopyrightText: 2026 Philippe TRESSARD
SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
-->

# Parité avec le site — et feuille de route

L'app ne recopie pas le site : elle en porte les écrans **un par un**, et cette
table dit, pour **chaque onglet de chaque page** du site, où il en est (#10).

| État | Sens |
|---|---|
| `fait` | l'écran natif existe et le registre des menus l'ouvre |
| `prévu` | un ticket le porte — colonne « Ticket », obligatoire |
| `site seulement` | l'app ne le portera pas ; elle renvoie au site, et le dit |

**Jugée en CI** (`scripts/verifier-parite.py`, lancé par `verifier-depot.sh`) :
un onglet du site absent d'ici, une ligne qui n'existe plus sur le site, un état
inconnu, un « prévu » sans ticket — et une page dite `fait` que
`CoproFirst/Navigation/RegistreDesMenus.swift` n'ouvre pas — font échouer la CI.
La liste des onglets du site est **générée** : [ONGLETS-DU-SITE.md](ONGLETS-DU-SITE.md)
(`scripts/generer.py`). Quand le site ajoute un onglet, la régénération
le fait apparaître, et la CI exige qu'on le classe ici.

**Une session = une section.** Chaque lot ne touche que la sienne : il passe ses
lignes de `prévu` à `fait` dans la PR qui livre l'écran, et ajoute une ligne au
registre des menus. Ni les lignes ni les sections ne se déplacent — deux sessions
parallèles ne se gênent pas.

## Feuille de route

1. **#10 — le contrôle de parité** : cette table, le registre des menus, un
   dossier par fonctionnalité, les composants communs (skill `swiftui-patterns`).
2. **Écrans des résidents, en quatre sessions parallèles** : #11, #12, #13, #14.
3. **#15** — Espace conseil syndical et Délégations.
4. **#16** — Administration, en partie.
5. **#17** notifications push : côté app livré (autorisation dans la cloche,
   appareil enregistré et retiré, notification touchée → la cloche de sa résidence) ;
   **#283** : sonne l'alerte d'une actualité marquée urgente par le conseil syndical ou
   l'administrateur — et, chez le conseil et l'administrateur, celle d'un dossier urgent (#889, coprofirst#4325) ; le relais est **allumé** (`RelaisPush`) depuis le 25/12/2026
   (#318). **#809** : la bannière dit le titre, les pastilles et le début du texte, lus par
   l'appareil sur une résidence au contrat 4.17.0 (`CoproFirstAvertissement`) — Apple n'en
   reçoit rien ; sa réception se constate sur un iPhone, à une vraie alerte.
   **#18** liens universels : le serveur sert l'AASA (coprofirst#2459) ; réception et
   porte de navigation codées ; la liste des domaines (`project.yml`) n'est pas arrêtée —
   #18 clos pour abandon le 17/11/2026.
6. **#20** — concordance quotidienne des fichiers générés avec coprofirst
   (charte, pages, onglets, contrat d'API) : un écart ouvre un ticket.

## La table

### Livré

Le fil, écran d'accueil de la résidence ouverte.

| Page | Onglet | État | Ticket | Note |
|---|---|---|---|---|
| `tableau-de-bord` | — | fait | #75 | Le fil (`Fonctions/Fil`) — parcours v2, #4 à #8 ; l'échéance d'une affaire datée sous son classement (délai servi, dates), #75 ; puis le nombre de suites du dossier, servi pour le lecteur (coprofirst#3853, au-dessus du plancher : rien d'une résidence qui ne le sert pas) ; la carte d'un Bug s'efface au Fil — allure d'archive, gouttière et classement « Bug » en gris —, selon `meta.affaire.discret` servi (jamais redérivé), la liste Dossiers non concernée ; l'Apple TV garde ses tuiles pleines, #733 ; à l'Apple TV, un dossier dit l'extrait servi de son texte (`meta.description`) et l'événement, et ses photos passent en rangée, #928 ; un dossier en stand-by porte « Stand-by jusqu’au … » (`stand_by_reprise` servi, contrat 4.40.0, coprofirst#4298, #879) |

### #11 — Mes dossiers

Session parallèle (écrans des résidents). Dossier : `Fonctions/Affaires`.

| Page | Onglet | État | Ticket | Note |
|---|---|---|---|---|
| `mes-demandes` | `liste` | fait | #11, #435, #701, #717 | Le nombre de suites d'un dossier sur sa carte, sur la ligne du classement (coprofirst#3853, relu dans le corps de GET /tickets au-dessus du plancher) ; recherche au serveur, Suivi, nature, « ce qui me concerne », archiver (conseil) ; les épinglées en tête, sous le bandeau « 📌 Épinglé » (hors d'une recherche), et la pastille sur la carte (#701, coprofirst#3713) ; « Nouveau dossier » sans pièces jointes (site), composée selon la saisie du compte — Essentielle range dans « Plus de détails » (#69), l'Édition aussi (#110) ; sur la fiche, une suite de l'Historique se corrige et s'efface depuis son entrée, selon le droit servi avec elle (#91, #93) ; une correction que l'affaire n'a pas suivie se dit, et l'état servi se propose (#187) ; 🚩 signaler l'affaire (qui la lit sans la corriger), signaler une suite d'un autre et masquer ce que publie son auteur (#286, contrat 2.9.0) ; sa réponse du fil se modifie ou se supprime tant que l'affaire n'est pas close (#211) ; plusieurs prestataires (#181) : un par ligne sur la fiche, ajoutés, retirés et réordonnés dans « Modifier » selon le droit servi — la Suite n'en pose pas (site) ; le menu « Partager » remplace 🔗 (copier le lien, « Partager… » du système) et, pour une affaire datée à venir que la résidence sert au contrat 2.15.0 (`agenda_propose`), « Ajouter à Calendrier » par la feuille d'iOS et « Autre agenda… » (#435, coprofirst#3164) ; l'auteur d'un dossier Bug décide de la proposition de reclassement de l'éditeur — l'encart du site sous la carte, « Garder privé » ou « Reclasser en « … » », confirmés (#717, coprofirst#3733, contrat 3.17.0) ; le stand-by d'un dossier (#879, coprofirst#4298, contrat 4.40.0) : « Stand-by jusqu’au … » sur sa carte et sa fiche, la case « En stand-by » et sa date de reprise dans la Suite du conseil, posée ou levée avec un commentaire ; « À confirmer » se propose quand la résidence le sert (`a_proposer`), et la clôture qui en sort porte sa « Date de fin » (`date_fin`, contrat 4.41.0, coprofirst#4298, #881) |
| `mes-demandes` | `kanban` | fait | #11, #181 | Le premier prestataire, puis « +N » ; fermé aux locataires ; le conseil déplace (glisser, ou « Déplacer vers… ») ; la fusion à la clôture reste au site |
| `mes-demandes` | `archives` | fait | #11 | Trois ans, par année, chacune repliable |

### #12 — Ma résidence et Annuaire

Session parallèle. Dossiers : `Fonctions/Residence`, `Fonctions/Annuaire`.

| Page | Onglet | État | Ticket | Note |
|---|---|---|---|---|
| `residence` | `fiche` | fait | #12, #936 | En lecture : la fiche, les documents et les rapports se déposent et se corrigent sur le site ; un bandeau par rubrique avec son compte, un seul ouvert à la fois (« Chargement impossible » quand elle ne s'est pas lue) ; un lien vers un document ou un rapport ouvre la sienne |
| `residence` | `carnet` | fait | #12, #259, #936 | Un bandeau par équipement, tel que le serveur les range : son compte, son dernier fait, ses visites attendues ; « À venir » sous « Contrat » quand il n'a pas commencé (servi, #259) ; le bilan de l'exercice (conseil syndical) et le filtre par année restent sur le site, et l'app le dit |
| `residence` | `reglement` | fait | #12, #71, #286 | Poser une question et lire les avis, la phrase servie sous le champ (`avertissement_question`, coprofirst#4131, #830 ; rien tant que la résidence ne la sert pas) — à renvois (fondements qui mènent aux extraits, sections pliées) ou d'avant ; signaler la réponse de l'assistant (contrat 2.9.0) ; publier dans la FAQ et supprimer restent sur le site |
| `annuaire` | — | fait | #12 |  |

### #13 — Mes lots & accès et Prestataires

Session parallèle. Dossiers : `Fonctions/Acces`, `Fonctions/Prestataires`.

| Page | Onglet | État | Ticket | Note |
|---|---|---|---|---|
| `mon-lot` | `lots` | fait | #13, #761, #766, #767, #820 | `Fonctions/Acces` — locataire, bailleur, autres ; au contrat 4.1.0, le nom courant et la désignation du règlement ; chaque lot sous le nom que le serveur lui donne ; au contrat 4.5.0, le locataire lit TOUS ses lots loués, une carte par propriétaire (badges confiés, inventaire, historique du bail), les terminés et les supprimés aux Archives (coprofirst#3974) ; au contrat 4.18.0, il commente ses baux et rend un lot, avec son motif, et lit les lots loués sans bail à côté de ses baux ; le bailleur voit ses locataires sans bail et leur retire un lot (coprofirst#4055) ; le tableau des charges renvoie au site (calculé dans son front) |
| `mon-lot` | `badges` | fait | #13, #720, coprofirst#3850, #908 | Détenus (le lot, « Chez le locataire » sauf au locataire), signaler perdu, nouvel accès, déclarer ; accès confiés (locataire), vue par locataire (bailleur) ; au contrat 3.18.0, la personne extérieure qui a un badge en main, et « Confier », « Modifier la personne », « Reprendre » selon `peut_confier` servi (#720, coprofirst#3777) ; devant une fiche d'avant une vente (`masquee`, contrat 4.29.0, coprofirst#4181), le libellé servi, « Confier » sur une saisie vierge et « Reprendre » (#850) ; la note du conseil pour l'occupant et « Modifié le … », quand la résidence les sert (coprofirst#3849, coprofirst#3850) — jamais le commentaire du conseil ; « Nouvel accès » (#908, coprofirst#4370) demande le motif, garde le commentaire à part et annonce ce que le syndic facturera, et « Mes demandes » dit le suivi servi de chaque demande, avec « Ma liste est à jour » |
| `mon-lot` | `telecommandes` | fait | #13, #720, coprofirst#3850 | Comme les badges |
| `mon-lot` | `location` | fait | #13, #744, #750, #754, #756, #767, #770, #820, #832, #872, #906 | Les baux de CE compte, conseil compris (un bloc par personne, baux actifs, archives, inventaire ; au contrat 3.36.0, l'historique des badges ; au contrat 3.41.0, les badges sous chaque bail, et l'entrée « non renseignée » quand personne ne la connaît ; au contrat 4.5.0, l'historique de chaque bail, badges compris, et les baux supprimés aux Archives, coprofirst#3974) ; au contrat 3.36.0 aussi, le bailleur remet et reprend les badges de TOUS ses lots : un par un sous le bail (contrat 3.41.0), « 🪄 Auto » pour les recommandés, « 🔑 Accès » pour choisir, filtrer par lot et tout récupérer (#770) ; au contrat 4.18.0, il commente un bail, et les lots rendus ou retirés sans bail sont aux Archives (coprofirst#4055), où l'alerte d'un lot rendu mène (#872) ; aucun lien d'ici vers les baux de la résidence (#793, coprofirst#4032) : ils sont en Espace CS › Baux (coprofirst#3918), l'administrateur hors du conseil y va par `admin` › `audit_lots` ; le reste (notes, inventaire, bail d'un copropriétaire) : sur le site, et l'app le dit ; au contrat 4.23.0, une sortie à venir se dit « enregistrée », jour compris, et s'annule (coprofirst#4132) ; les personnes et leurs lots se plient, un seul ouvert à chaque étage (#906, coprofirst#4364) |
| `mon-lot` | `fiche` | fait | #792, coprofirst#4026 | `Fonctions/Acces/MaFiche` — ouverte à tous, d'une résidence au contrat 4.14.0 (porte `maFiche`) : la fiche de la personne connectée, par les vues des fiches du conseil, sans « À vérifier » ni lien vers un lot ou une autre personne, la note adressée à l'occupant sous son badge, et son PDF dans Coup d'œil ; les plans de ses lots sous « Lots et liens » (#747) ; le PDF est composé par le serveur |
| `prestataires` | `prestataires` | fait | #13, #207 | `Fonctions/Prestataires` : recherche, filtres, fiches ; avis en trois états, badge de moyenne, récapitulatif servi par exercice et par intervention, avis dépliables ; noter (le conseil, `est_moderateur` servi), choisir l'affaire (`affaires-a-noter`, recherche servie, confirmation de l'ajout), corriger son avis (`peut_modifier` servi), retirer un avis (le conseil) ; créer, corriger, archiver une fiche : sur le site |
| `prestataires` | `contrats` | fait | #13, #125, #185, #207 | Résumé, échéances, fréquence servie, documents, résiliation et remplacement servis (contrat ≥ 1.29.0) ; « ⭐ Noter » le prestataire du contrat (le conseil, #207) ; la saisie du contrat reste au site |
| `prestataires` | `consommations` | fait | #13 | En lecture : compteurs, relevés par année, photos |

### #14 — Communauté, FAQ, Profil et Notifications

Session parallèle. Dossiers : `Fonctions/Communaute`, `Fonctions/FAQ`, `Fonctions/Profil`, `Fonctions/Notifications`.

| Page | Onglet | État | Ticket | Note |
|---|---|---|---|---|
| `communaute` | `sondages` | fait | #14, #38 | Liste ; fiche comme celle du site (`SondageView`) : réponse à préciser, commentaire, charte, résultats et réponses libres (visibles avant la clôture : provisoires, au-dessus du vote), fil des commentaires (commenter, retirer, signaler, masquer ce que publie l'auteur — #286) ; créer, modifier, stopper : site (conseil syndical) |
| `communaute` | `idees` | fait | #14, #286 | Liste, filtre, vote, réponses, signalement, proposer ; masquer ce que publie l'auteur d'une réponse (#286 ; une idée ne dit pas son auteur) ; corriger, statut, supprimer : site |
| `communaute` | `annonces` | fait | #14, #286 | Filtres, tri, détail, contact, statut (auteur), réponses, déposer sans photo ; masquer ce que publie l'auteur d'une annonce ou d'une réponse (#286, contrat 2.9.0) ; corriger, photos : site |
| `communaute` | `avis` | fait | #14 | Liste, filtre, donner, corriger, archiver, restaurer ; répondre, retenir, exporter : site |
| `faq` | — | fait | #14 | Lecture ; rédaction et réorganisation : site. Les catégories qu'un statut ne lit pas ne sont pas servies (`GET /faq`, coprofirst#2506, livré le 04/11/2026) : l'app n'affiche que ce qu'elle reçoit, rien à masquer |
| `profil` | — | fait | #14, #166, #286, #443, #837, #875, #892, #893 | Sous « Plus », l'arrivée ou l'achat déclaré : lire, compléter, effacer (#837, contrat 4.28.0, coprofirst#4130), saisie d'une affaire comprise (#69), suppression du compte : immédiate, session fermée et appareil vidé (#875, coprofirst#4291), une demande déposée avant restant retirable (#166), après une réinitialisation la revue des moyens d'entrer (garder ou retirer, mot de passe, « Plus tard » ; #868, contrat 4.34.0, coprofirst#4266), personnes masquées et « Ne plus masquer » (#286, contrat 2.9.0), la case courriel « Des autres bâtiments » là où elle agit (#831, contrat 4.21.0), Mes appareils › Mes TV : appairer une Apple TV par son code et un nom, la liste, le retrait (#443, contrat 2.18.0, au plancher depuis #473, à tout profil) ; les droits RGPD au mot près du site, en anglais la traduction acceptée sous l'avis que le français fait foi (coprofirst#4203), et la note sur les statistiques rattachées au compte (#854, coprofirst#3303) ; la question de la mesure d'audience, à l'ouverture et sous « Vos droits » (#858, coprofirst#4226, contrat 4.32.0 ; posée quand la résidence le dit et sa fermeture signalée, contrat 4.37.0, coprofirst#4255 — l'iPhone rejuge à chaque relecture du compte, retour au premier plan compris, Android une fois à l'ouverture ; l'interrupteur de refus sur une résidence plus ancienne ; « Oui, avec mon nom » / « Non, anonyme », la question reposée et « Plus tard » là où la résidence compte sans nom, #871, contrat 4.38.0, coprofirst#4287 — Android coprofirst-android#769) ; photo de profil : la choisir et la changer, avec un aperçu avant l'envoi (#893) ; la retirer, sans confirmation (contrat 4.45.0, coprofirst#4351) ; étages, démarche nouvel arrivant, décor des fêtes : site « Emménagez-vous dans la résidence ? » dit la différence avec créer son seul compte (#892). |
| `notifications` | — | fait | #14, #17 | La cloche de chaque écran ; une notification push ouvre au toucher ce dont elle parle, ou la cloche de sa résidence (#17, #809) ; une alerte montre ses pastilles servies (contrat 4.17.0) et, touchée, ouvre son dossier, sa page, sa rubrique de la Communauté ou le Profil (#809) — l'élément visé d'une rubrique (une idée, une annonce) n'est pas déplié : la rubrique s'ouvre |

### #15 — Espace conseil syndical et Délégations

Après les écrans des résidents. Dossiers : `Fonctions/EspaceCS`, `Fonctions/Delegations`. Les onglets de l'Espace CS se rangent sous les rubriques du site (`groupe` de `pages.ts`, coprofirst#4363, #905 : `Rubrique`, `BarreSoulignee`), dans son ordre ; le Paramétrage aussi, sur les onglets que l'app porte.

| Page | Onglet | État | Ticket | Note |
|---|---|---|---|---|
| `espace-cs` | `validations` | fait | #15, #837, #873, #887, #892 | Approuver (« Nouvel Arrivant ») ou rejeter un compte, ce qu'il a dit de son arrivée ou de son achat et les lots de sa société à cocher (#837, contrat 4.28.0), ceux que son nom ne suffit pas à lui attribuer (#873, contrat 4.33.0), accepter (codes remis) ou rejeter une demande d'accès ; l'annonce de la validation est celle du serveur, avec son ton (#55) ; au contrat 4.30.0, les départs (coprofirst#4132, #840) : une entrée mène à la page du site, où ils se suivent et se décident ; au contrat 4.42.0, deux locataires sur un même lot : « Même foyer » ou « Enregistrer un départ » (coprofirst#4323) À une résidence au contrat 4.44.0, l'accueil se partage sur le groupe, case cochée d'avance (#892). |
| `espace-cs` | `badges` | fait | #15, coprofirst#3702, #690, #691, #720, #719, #758, #929, #937, #943 | Recherche, type, une ligne par porteur, repliée à l'arrivée, avec le nombre de ses accès — dépliée, ses badges puis ses télécommandes, une seule ouverte à la fois, et d'office quand elle est seule à répondre (#929, coprofirst#4423) ; la clé servie du porteur fait la ligne, jamais montrée : deux personnes au même nom ont chacune la leur (#937, coprofirst#4424 ; au plancher depuis v4.92.3, #946) ; « Porteur non renseigné » se cherche sous ces mots et ses accès ne redisent pas le tiret servi (propre à l'app, #937) ; pas de tri par colonne (le site déplie alors toute la liste) ; porteur (rangé par le rang servi, #55 ; « Sans compte », « Prestataire »), lot, accès, état, « Exception CS », commentaire du conseil et note pour l'occupant (#943), la date de dernière modification et son auteur (contrat 3.16.0, #719) ; au contrat 3.18.0, la personne extérieure qui a l'accès en main (#720) ; au contrat 3.41.0, le locataire chez qui est un badge remis, inscrit ou non (#758) ; en tête, les écarts des badges à leurs lots et, au contrat 3.14.0, ceux des télécommandes à leurs accès fixes, chacun avec ce qu'il cite (les lots, puis, au contrat 3.15.0, les accès sans lot). Le conseil enregistre un accès, le corrige (type excepté ; état, lieux ouverts avec la proposition tirée des lots, exception, note pour l'occupant, commentaire, dossier lié, et qui le détient : un lot ou un résident, une personne extérieure, un prestataire, personne) et exporte chaque type en classeur ; l'administration seule retire une ligne (#943). Une feuille au lieu du formulaire dans la ligne, le lot et la personne en main choisis sur une page à recherche ; le filtre « En stock » et la file des demandes et du stock restent au site |
| `espace-cs` | `materiel` | fait | #910, #897, #927 | Au contrat 4.47.0 (coprofirst v4.79.0, coprofirst#4362), au plancher depuis v4.82.4 (#897) : la liste, la recherche et les filtres « Type » et « Suivi » ; « Je prends », « Je rends », « Vu » en un appui ; « Confier à… » (un compte, une entreprise du carnet ou une personne sans compte), « Autre date » et la garde permanente, perdu, introuvable, retrouvé, en panne, réparé ; ajouter et corriger une fiche, l'archiver, la restaurer, la supprimer (administration, aux Archives) ; « Qui l'a eu », chaque emprunt fini avec le jour et l'heure de Paris de la prise et du retour, et qui a enregistré le retour ou la perte quand ce n'est pas l'emprunteur (#935, coprofirst#4436) ; les étiquettes en PDF. État, exemplaires à leur place, retard et tournée lus tels que servis ; un refus dit la phrase du serveur et la liste se relit. Ce qu'une clé ouvre, l'ajout et le retrait de photos et « Ouvrir un dossier » pour une panne restent au site ; le QR code d'une étiquette ouvre encore le site : l'app sait déplier la fiche de `/espace-cs/materiel#objet-<id>` (#926 ; le rappel d'un retard, touché dans la cloche, l'ouvre déjà), et les installations ne lui confieront cette adresse qu'après la sortie d'une version qui la connaît. Un bandeau par type, tous pliés à l'arrivée, un seul ouvert à la fois, les Archives comprises ; une fiche ajoutée ouvre le sien. Un consommable (coprofirst#4415, #927) se tient en stock : « J’en prends » d'un appui, « Réapprovisionner » en feuille — ce qu'on ajoute, jamais le nouveau total —, « 12 en stock », « Épuisé » et son suivi ; au-delà de 999 pièces, la feuille dit ce qui tient encore (#939, coprofirst#4444) ; il ne se prête pas, ne tombe pas en panne, et son total se recompte à la correction. Sa fiche se CRÉE sur le site. Un type que l'app ne connaît pas garde un bandeau, « Type à voir sur le site », et se lit sans se prêter : « Vu », l'étiquette, corriger et archiver restent, sa quantité se lit sans se régler (#927). Le périmètre du rangement se choisit dans la feuille, au-dessus du lieu exact, et la carte dit le lieu servi devant lui (« 📍 Bât. A — Crochet 1 »), que la recherche lit aussi (#934, coprofirst#4435 ; au plancher depuis v4.92.3, #946). |
| `espace-cs` | `reporting` | fait | #15 | Suivi des affaires et des entretiens périodiques (chiffres, répartitions croisées, affaires) ; Renouvellements, le relevé servi (#56) ; relance du syndic, points CS / Syndic, résumés, fusion, PDF et Prestataires restent au site |
| `espace-cs` | `annonces-hall` | fait | #15 | Créer (titre, message, périmètre, format, Diffusion CS / syndic / copie), archives : renvoyer, archiver, restaurer, supprimer — les gestes que le serveur ouvre (#56) ; photos, assistant, aperçu, reprise du fil, WhatsApp et PDF restent au site |
| `espace-cs` | `annuaire` | fait | #15 | Conseil (AG, WhatsApp, président) et syndic (cabinet, interlocuteur principal, ordre), fiches à ajouter, corriger, retirer ; le rapprochement servi à la frappe (#55) : le logement par le nom, l'inscrit par le prénom et le nom au contrat 4.48.0 (v4.82.0), « Délier » (#907) ; l'inscrit lié nommé sur la carte et dans la fiche, et la question quand une fiche renommée reste liée à un autre (#924) — « Le nouvel ordre n'est pas enregistré : il le sera avec la fiche » n'a pas lieu ici, une fiche se modifie seule dans sa feuille ; les consignes de la fiche arrivant restent au site |
| `espace-cs` | `courriels` | fait | #15 | Le journal de la relève : verdict, motif, affaire rejointe |
| `espace-cs` | `fiches` | fait | #746, #755, #764, #765, #837, #873 | Au contrat 4.4.0 (coprofirst#3780, coprofirst#3954, coprofirst#3972) : la recherche et ses filtres, la fiche complète d'une personne, avec ou sans compte, et celle d'un lot, tous ses occupants, copropriétaires et porteurs compris, chacun vers la sienne ; la fiche d'un lot mène au plan des lots de l'app (#747) ; au contrat 4.28.0, l'arrivée ou l'achat déclaré, à compléter et à régler bien par bien (#837) — enregistrer la vente reste au site ; au contrat 4.33.0, les lots à ce nom de famille à rattacher à un compte actif (coprofirst#4231, #873). L'export en PDF et le lien à copier restent au site |
| `espace-cs` | `baux` | fait | #744, #754, #756, #760, #767, #820, #832, #837, #872, #887, #892, #906 | Tous les baux de la résidence, actifs et archivés ; au contrat 3.19.0, enregistrer un nouvel arrivant, corriger un locataire, terminer un bail (coprofirst#3918) ; au contrat 3.36.0, un bloc par personne, confier et reprendre les badges d'un bail, leur historique (coprofirst#3934) ; au contrat 3.38.0, le message de bienvenue d'un locataire, une fois par personne (coprofirst#3935) ; au contrat 3.41.0, les badges sous leur bail, à remettre et à rendre un à un (coprofirst#3955), et une date d'entrée facultative (coprofirst#3956) ; au contrat 4.5.0, l'historique de chaque bail et les baux supprimés aux Archives (coprofirst#3974) ; au contrat 4.18.0, commenter un bail, et les lots rendus sans bail aux Archives (coprofirst#4055), où mène leur alerte (#872) ; notes, inventaire et bail d'un copropriétaire restent au site ; au contrat 4.23.0, une sortie à venir se dit « enregistrée », jour compris, et s'annule (coprofirst#4132) ; au contrat 4.28.0, le bail préparé depuis la fiche d'un locataire, à son compte (#837) ; au contrat 4.42.0, les locataires successifs de chaque lot aux Archives (coprofirst#4323) Le message de bienvenue part aussi au groupe, case cochée d'avance (#892) ; la liste se cherche (locataire, bailleur, lot, courriel, téléphone) et se plie par personne puis par lot (#906) ; au contrat 4.46.0, qui loue, à côté du locataire (coprofirst#4364) |
| `espace-cs` | `plan-lots` | fait | #747 | Plan des niveaux, contour de la résidence, coupe, recherche et fiche d’un lot (contrat 4.12.0)  ; les photos des sous-sols et des places s’ouvrent de la coupe (coprofirst#3856) ; au bout de « Voir sur le plan des lots », la coupe défile jusqu’au lot, et le plan le nomme et grossit une petite forme, de nouveau à chaque demande ; la coupe amène aussi à l’écran le premier lot trouvé, à la validation de la recherche ou au passage sur elle ; déposer et retirer des photos reste au site |
| `delegations` | — | fait | #15 | Liste, Accepter (l'aidant), Révoquer, Nouvelle délégation (conseil) ; lecture seule (coprofirst#1534) ; gestes servis (`peut_accepter`, `peut_revoquer`) et réponses typées (#56) |

### #16 — Administration, en partie

Après l'Espace CS. Quatre onglets dans l'app ; le reste du Paramétrage est « site seulement » (arbitrage du 03/11/2026), et l'app le signale : la pastille « Sur le site » liste les onglets que le compte ouvre, chacun avec son lien. Dossier : `Fonctions/Admin`, cadre commun `Commun/Onglets/`.

| Page | Onglet | État | Ticket | Note |
|---|---|---|---|---|
| `admin` | `a_traiter` | fait | #16 | La file des comptes et des commandes, la même que l'Espace CS ; les demandes de profil (approuver, rejeter avec motif) |
| `admin` | `utilisateurs` | fait | #16, #89, #94 | Recherche, type, compte ; la fiche : communauté (bannissement servi), rôles (les gestes que le serveur sert, contrat ≥ 1.18.0 ; « Opérateur désigné par l'exploitant » sur une instance commune, « votre compte » dans la confirmation), auto-match, suppression. Contrat 4.34.0 (#859, coprofirst#4264) : Admin et Opérateur se donnent avec son mot de passe (les rôles que le serveur dit « sous preuve ») ; « A changé de nom, avant : … » et la confirmation du nouveau nom. Modifier et l'accueil d'un arrivant restent au site, comme les rôles d'une installation antérieure ; sans mot de passe sur son compte, le lien pour en recevoir un (#868) |
| `admin` | `audit_lots` | site seulement | #16, #793 | Paramétrage : l'app renvoie au site ; sous ce renvoi, le chemin vers Espace CS › Baux, comme sur le site (la page du site pour qui n'a pas l'Espace CS) |
| `admin` | `telemetry` | fait | #16 | Quatre vues, filtre gestionnaire, nombres clés, graphe, accès site ou application (contrat 1.31.0, coprofirst#2726), pages et leur accès (en Année et Total, « Utilisateurs cumulés » et la phrase du site, #869, coprofirst#4263), utilisateurs actifs ; les six autres sections restent au site |
| `admin` | `imports` | site seulement | #16 | Paramétrage : l'app renvoie au site |
| `admin` | `copropriete` | site seulement | #16 | Paramétrage : l'app renvoie au site |
| `admin` | `perimetres` | site seulement | #16 | Paramétrage : l'app renvoie au site |
| `admin` | `equipements` | site seulement | #16 | Paramétrage : l'app renvoie au site |
| `admin` | `lots` | site seulement | #16 | Paramétrage : l'app renvoie au site |
| `admin` | `badges` | site seulement | #16, #897 | Paramétrage : l'app renvoie au site |
| `admin` | `fonctionnement` | site seulement | #16 | Paramétrage : l'app renvoie au site |
| `admin` | `legal` | site seulement | #16 | Paramétrage : l'app renvoie au site |
| `admin` | `services` | site seulement | #16 | Paramétrage : l'app renvoie au site |
| `admin` | `smtp` | site seulement | #16 | Paramétrage : l'app renvoie au site |
| `admin` | `whatsapp` | site seulement | #16 | Paramétrage : l'app renvoie au site |
| `admin` | `ia` | site seulement | #16 | Paramétrage : l'app renvoie au site |
| `admin` | `pages` | site seulement | #16 | Paramétrage : l'app renvoie au site |
| `admin` | `connexion` | site seulement | #16 | Paramétrage : l'app renvoie au site |
| `admin` | `emails` | site seulement | #16 | Paramétrage : l'app renvoie au site |
| `admin` | `installation` | site seulement | #16 | Paramétrage : l'app renvoie au site |
| `admin` | `maintenance` | fait | #16 | Santé des tâches (opérateur), dernier export (administration) ; lancer, vérifier, exporter restent au site |
| `admin` | `installations` | site seulement | #16 | Paramétrage : l'app renvoie au site |

### Hors des onglets — l'Apple Watch (#226)

La montre ne porte **aucun onglet** du site : la table ci-dessus ne la compte pas, et
`verifier-parite.py` ne la juge pas. Son périmètre se déclare ici, en lecture seule ; tout
le reste se lit à l'iPhone. Son pendant Wear OS est la ligne 32 de coprofirst-android#12.

| Sur la montre | Ce qu'elle montre | Lot |
|---|---|---|
| La cloche | Celle de la dernière résidence ouverte, lue par `GET /notifications` avec un jeton propre à la montre. On y voit les non lues devant, les urgentes en tête, « Déjà lues » repliée, et pour chaque alerte son détail et l'icône de son type. par Handoff, l'iPhone propose d'ouvrir la cloche de cette résidence | #292, #306 |
| Le hors ligne | La dernière cloche lue, datée, pendant sept jours au plus (la durée de l'iPhone). Elle est effacée quand la montre n'est plus reliée | #315 |
| Le widget | Des nombres seulement (« 2 nouvelles alertes · dont 1 urgente »), et sur le cadran le logo, avec un point s'il y a du non lu. Ni titre ni nom de résidence | #315 |
| Ce qu'elle ne fait pas | Aucun geste : ni marquer lu, ni supprimer, ni répondre. Rien des affaires, de la résidence, de la communauté ni de l'administration | — |

**Liaison allumée** (`LiaisonMontre.active`) depuis la 1.2, sur le geste de Philippe du
26/11/2026 ; celle de Wear OS s'allume de son côté (coprofirst-android#207).

### Hors des onglets — une valeur servie que l'app ne connaît pas (#449)

Une installation plus récente peut servir une valeur qu'aucune table de l'app ne connaît
encore (#444). L'app la dit par une phrase de repli, jamais par son code (`ReplisServis`,
`scripts/verifier-replis.py`).

| Valeur inconnue | iOS | Android | Écart |
|---|---|---|---|
| État d'une demande du Profil | « État à voir sur le site » | « État à voir sur le site » (coprofirst-android#424) | aucun |
| État ou statut d'un accès, d'un objet, d'un bail, d'une annonce, d'une affaire, d'une délégation, d'un avis, d'un message, d'une visite, d'une tâche | « État à voir sur le site » | à aligner (coprofirst-android#430) | déclaré |
| Statut ou rôle d'un compte | « Statut à voir sur le site », « Rôle à voir sur le site » | à aligner | déclaré |
| Type d'un accès, d'un objet, d'un prestataire, d'une annonce ; catégorie d'une annonce | « Type à voir sur le site », « Catégorie à voir sur le site » | à aligner | déclaré |
| Gravité d'un constat, nom d'une tâche | « À voir sur le site » | à aligner | déclaré |
| Urgence d'une échéance de Renouvellements (contrat, diagnostic) | « État à voir sur le site », neutre ; un contrat hors de l'année que les groupes du site ne rangent pas va dans « Autres échéances » (#511) | fait (coprofirst-android#448, 24c357b) | aucun |
| Équipement de la résidence | son code, qui nomme son groupe au carnet | — | exception du juge |
