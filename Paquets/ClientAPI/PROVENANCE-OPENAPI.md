<!--
SPDX-FileCopyrightText: 2026 Philippe TRESSARD
SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
-->

# Provenance de `openapi.json`

GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.

| | |
|---|---|
| Source | philippe-tressard/coprofirst v3.158.1 (commit 925440f85fe1ccfb70c65ce4d4ae7b6ffbacff13), pièce jointe `openapi.json` de la release |
| Commit | `925440f85fe1ccfb70c65ce4d4ae7b6ffbacff13` (`v3.158.1`) |
| Version du contrat | `3.15.0` (`info.version` du contrat publié, servie par chaque installation en `version_contrat` de `GET /config`) |
| Préfixe servi | `/api` : les chemins du schéma s'entendent sous `https://<hôte>/api` |
| Normalisation | `anyOf: [X, null]` réécrit en `type: [X, "null"]` (`$ref` : nullabilité retirée) — le générateur supprimait ces champs ; paramètres `in: cookie` retirés — iOS envoie les cookies de session seul ; toute énumération d'un schéma servi OUVERTE en `anyOf: [enum, string]` — une valeur neuve d'une installation plus récente se lit au lieu de faire tomber la réponse (#444) |
| Au-dessus du plancher | `/tickets/{ticket_id}/reclassement` et `DecisionReclassement`, `PropositionReclassement`, de v4.6.0 (contrat 3.17.0) — porte `VersionContrat.reclassement` |
