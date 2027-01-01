<!--
SPDX-FileCopyrightText: 2026 Philippe TRESSARD
SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
-->

# L'Apple Watch

Une page du [README](../README.md), « L'Apple Watch ».

La cible `CoproFirstWatch` (watchOS 10, #226) montre au poignet la cloche de la dernière
résidence ouverte sur l'iPhone : les non lues d'abord, les urgentes devant, puis « Déjà
lues », repliée ; un toucher ouvre l'alerte entière. Elle ne fait que lire — rien ne s'y
marque comme lu. Chaque alerte porte l'icône de son type (`TypesNotification`, publiée par
coprofirst#2802).

**La liaison** (lot 2), **allumée** pour la 1.2 (`LiaisonMontre.active`, geste de Philippe du
26/11/2026 ; celle de Wear OS reste la sienne, coprofirst-android#207) : à l'ouverture d'une résidence, si une montre jumelée porte l'app,
l'iPhone demande un jeton de montre (coprofirst#2771 : la cloche seule, 30 jours) — renouvelé
s'il en a déjà un — et le passe à la montre par WatchConnectivity, avec l'adresse et le nom de
la résidence ; à la déconnexion, il le retire et efface la montre. L'iPhone ne garde que
l'identifiant de la montre ; la montre garde le jeton à son Trousseau et lit `GET
/notifications` avec lui en porteur. Un jeton échu ou refusé : la montre dit de l'ouvrir par
l'iPhone. « Continuer sur l'iPhone » passe par Handoff (`ClocheSurLiPhone`). Mêmes gestes que
la montre Wear OS.

**Hors ligne et widget** (lot 3) : la dernière cloche lue se garde sur la montre (7 jours,
comme l'iPhone ; effacée dès que la montre n'est plus reliée) et se montre sans réseau sous
« Hors ligne — à jour au … ». Le widget watchOS dit, dans la pile, « 2 nouvelles alertes ·
dont 1 urgente » et, sur le cadran, le logo avec un point s'il y a du non lu — jamais un
titre ni une résidence. Il lit le résumé que l'app écrit dans l'App Group
`group.fr.coprofirst.app` après chaque lecture, y compris au rafraîchissement d'arrière-plan
(toutes les 30 min au mieux).

Elle compile les fichiers de l'app que `project.yml` nomme — la charte, le texte du site,
l'alerte servie, le message de liaison — et joue ses tests et ceux du code partagé sur
watchOS (`-api-simulee` : une résidence inventée, `-cloche vide|injoignable|refusee|horsligne|<nombre>`).
Elle n'est **embarquée** dans l'app iPhone qu'à l'archive (`ARCHIVE_AVEC_MONTRE=true bash
scripts/generer-projet.sh`, `project-archive.yml`) : la CI la construit dans son job à part,
et refait l'archive avec la montre embarquée (`bash scripts/verifier-archive-montre.sh`, #324).
Elle importe le client d'API sous son nom habituel, `ClientAPI`, mais reçoit le module
`ClientAPIMontre` : le même code sous un autre nom de cible, sans quoi le greffon OpenAPI
écrivait deux fois le même dossier dans le build commun.

```bash
APPAREIL=montre bash scripts/tests-simulateur.sh
```
