<!--
SPDX-FileCopyrightText: 2026 Philippe TRESSARD
SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
-->

# Provenance de `openapi.json`

GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.

| | |
|---|---|
| Source | philippe-tressard/coprofirst v3.155.0 (commit a992cfff0e7d8958ee2f6d24c69becafb9ccc671), pièce jointe `openapi.json` de la release |
| Commit | `a992cfff0e7d8958ee2f6d24c69becafb9ccc671` (`v3.155.0`) |
| Version du contrat | `3.11.0` (`info.version` du contrat publié, servie par chaque installation en `version_contrat` de `GET /config`) |
| Préfixe servi | `/api` : les chemins du schéma s'entendent sous `https://<hôte>/api` |
| Normalisation | `anyOf: [X, null]` réécrit en `type: [X, "null"]` (`$ref` : nullabilité retirée) — le générateur supprimait ces champs ; paramètres `in: cookie` retirés — iOS envoie les cookies de session seul ; toute énumération d'un schéma servi OUVERTE en `anyOf: [enum, string]` — une valeur neuve d'une installation plus récente se lit au lieu de faire tomber la réponse (#444) |
| Au-dessus du plancher | `/acces/admin/constats-telecommandes` et aucun schéma, de v3.157.0 (contrat 3.14.0) — porte `VersionContrat.constatsTelecommandes` |
