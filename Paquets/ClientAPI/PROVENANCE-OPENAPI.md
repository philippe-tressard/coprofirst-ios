<!--
SPDX-FileCopyrightText: 2026 Philippe TRESSARD
SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
-->

# Provenance de `openapi.json`

GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.

| | |
|---|---|
| Source | philippe-tressard/coprofirst v4.5.0 (commit a5eb984788c2c9813f3bdf3cf998c069c5eaea19), pièce jointe `openapi.json` de la release |
| Commit | `a5eb984788c2c9813f3bdf3cf998c069c5eaea19` (`v4.5.0`) |
| Version du contrat | `3.16.0` (`info.version` du contrat publié, servie par chaque installation en `version_contrat` de `GET /config`) |
| Préfixe servi | `/api` : les chemins du schéma s'entendent sous `https://<hôte>/api` |
| Normalisation | `anyOf: [X, null]` réécrit en `type: [X, "null"]` (`$ref` : nullabilité retirée) — le générateur supprimait ces champs ; paramètres `in: cookie` retirés — iOS envoie les cookies de session seul ; toute énumération d'un schéma servi OUVERTE en `anyOf: [enum, string]` — une valeur neuve d'une installation plus récente se lit au lieu de faire tomber la réponse (#444) |
| Au-dessus du plancher | `/tickets/{ticket_id}/reclassement` et `DecisionReclassement`, `PropositionReclassement`, de v4.6.0 (contrat 3.17.0) — porte `VersionContrat.reclassement`<br>`/acces/{type_cle}/{objet_id}/personne-exterieure` et `PersonneExterieureBody`, `PersonneExterieureOut`, de v4.7.0 (contrat 3.18.0) — porte `VersionContrat.personneExterieure`<br>`/bailleur/baux-du-conseil`, `/bailleur/arrivants`, `/bailleur/arrivants/{bail_id}`, `/bailleur/arrivants/{bail_id}/terminer` et `BailArrivantOut`, `ArrivantCreate`, de v4.9.0 (contrat 3.19.0) — porte `VersionContrat.arrivants`<br>`/auth/passkeys/connexion/defi`, `/auth/passkeys/connexion` et `PasskeyPresentee`, de v4.10.0 (contrat 3.20.0) — porte `VersionContrat.passkeys`<br>`/admin/fiches/recherche`, `/admin/fiches/personnes/{compte_id}`, `/admin/fiches/lots/{lot_id}`, `/admin/fiches/sans-compte/{reference}` et `Choix`, `FiltresRecherche`, `LigneRecherche`, `ResultatRecherche`, `TypeLien`, `AccesFiche`, `AffaireFiche`, `BailFiche`, `CommandeFiche`, `CompteFiche`, `DelegationFiche`, `ElementParticipation`, `FichePersonne`, `LotDeLaPersonne`, `MandatFiche`, `Participation`, `PersonneLiee`, `DocumentFiche`, `FicheLot`, `FicheSansCompte`, de v4.30.0 (contrat 4.4.0) — porte `VersionContrat.fiches`<br>`/bailleur/arrivants/{bail_id}/acces`, `/bailleur/arrivants/{bail_id}/remettre-acces`, `/bailleur/arrivants/{bail_id}/rendre-acces`, `/bailleur/arrivants/{bail_id}/acces/historique`, `/bailleur/baux/{bail_id}/acces/historique` et `RemiseAccesOut`, de v4.25.0 (contrat 3.36.0) — porte `VersionContrat.accesDuBail`<br>`/bailleur/arrivants/{bail_id}/bienvenue` et `BienvenueIn`, `BienvenueOut`, de v4.27.0 (contrat 3.38.0) — porte `VersionContrat.bienvenue`<br>`/bailleur/acces-des-baux`, `/bailleur/acces-des-baux-du-conseil` et `AccesDuBailOut`, de v4.28.0 (contrat 3.41.0) — porte `VersionContrat.badgesDesBaux`<br>`LotRead` complété de `designation_reglement`, `nom_courant`, facultatifs |
