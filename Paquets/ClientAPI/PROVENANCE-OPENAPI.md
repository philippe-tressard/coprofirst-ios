<!--
SPDX-FileCopyrightText: 2026 Philippe TRESSARD
SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
-->

# Provenance de `openapi.json`

GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.

| | |
|---|---|
| Source | philippe-tressard/coprofirst v3.130.1 (commit 163b0ec70dce07309bdac6a5e87e67386322d343), pièce jointe `openapi.json` de la release |
| Commit | `163b0ec70dce07309bdac6a5e87e67386322d343` (`v3.130.1`) |
| Version du contrat | `2.17.0` (`info.version` du contrat publié, servie par chaque installation en `version_contrat` de `GET /config`) |
| Préfixe servi | `/api` : les chemins du schéma s'entendent sous `https://<hôte>/api` |
| Normalisation | `anyOf: [X, null]` réécrit en `type: [X, "null"]` (`$ref` : nullabilité retirée) — le générateur supprimait ces champs ; paramètres `in: cookie` retirés — iOS envoie les cookies de session seul ; toute énumération d'un schéma servi OUVERTE en `anyOf: [enum, string]` — une valeur neuve d'une installation plus récente se lit au lieu de faire tomber la réponse (#444) |
| Au-dessus du plancher | `/televisions`, `/televisions/{television_id}` et `TelevisionConfirmee`, `TelevisionDemandee`, `TelevisionLue`, de v3.131.0 (contrat 2.18.0) — porte `VersionContrat.televisions`<br>la mesure d'audience par jeton d'appareil (coprofirst#3195, #456), sur une route du plancher, de v3.132.0 (contrat 2.19.0) — porte `VersionContrat.mesureParJeton` |
