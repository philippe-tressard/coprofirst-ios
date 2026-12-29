<!--
SPDX-FileCopyrightText: 2026 Philippe TRESSARD
SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
-->

# Provenance de `openapi.json`

GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.

| | |
|---|---|
| Source | philippe-tressard/coprofirst v4.60.1 (commit 33959027c64924ad496687ab7982a438f23afe7b), pièce jointe `openapi.json` de la release |
| Commit | `33959027c64924ad496687ab7982a438f23afe7b` (`v4.60.1`) |
| Version du contrat | `4.32.0` (`info.version` du contrat publié, servie par chaque installation en `version_contrat` de `GET /config`) |
| Préfixe servi | `/api` : les chemins du schéma s'entendent sous `https://<hôte>/api` |
| Normalisation | `anyOf: [X, null]` réécrit en `type: [X, "null"]` (`$ref` : nullabilité retirée) — le générateur supprimait ces champs ; paramètres `in: cookie` retirés — iOS envoie les cookies de session seul ; toute énumération d'un schéma servi OUVERTE en `anyOf: [enum, son type]`, chaîne ou entier — une valeur neuve d'une installation plus récente se lit au lieu de faire tomber la réponse (#444) |
| Au-dessus du plancher | `/admin/utilisateurs/{utilisateur_id}/lots-du-nom`, `/admin/utilisateurs/{utilisateur_id}/lots-du-nom/confirmer` et `LigneProposee`, `LotsDuNom`, `PorteurDuNom`, `LotsDuNomConfirmes`, de v4.61.0 (contrat 4.33.0) — porte `VersionContrat.lotsDuNom`<br>`/auth/question-mesure/fermer` et aucun schéma, de v4.63.0 (contrat 4.37.0) — porte `VersionContrat.questionMesure`<br>`/auth/moyens-d-entree/revue` et `MoyenDesigne`, `Revue`, de v4.62.0 (contrat 4.34.0) — porte `VersionContrat.moyensDEntree`<br>`/auth/question-mesure/plus-tard` et aucun schéma, de v4.65.0 (contrat 4.38.0) — porte `VersionContrat.questionPlusTard`<br>l'effacement immédiat du compte, sur `/auth/demande-suppression` et son paramètre `effacement_immediat`, de v4.67.0 (contrat 4.39.0) — porte `VersionContrat.suppressionImmediate`<br>le stand-by d'un dossier, sur une route du plancher, de v4.68.0 (contrat 4.40.0) — porte `VersionContrat.standBy`<br>la date de fin d'un dossier clos depuis « À confirmer », sur une route du plancher, de v4.69.0 (contrat 4.41.0) — porte `VersionContrat.aConfirmer`<br>`DemandeSuppressionCreate` complété de `effacement_immediat`, `raison`, facultatifs<br>`DemandeSuppressionRead` complété de `compte_efface`, facultatifs<br>`EtatDemandeSuppression` complété de `raisons`, facultatifs<br>`UserRead` complété de `moyens_a_revoir`, facultatifs<br>`AccesAdminOut` sans `personne_exterieure`, `peut_confier`, `locataire_nom`, lus un à un (#727)<br>`AccesPorteur` sans `personne_exterieure`, `peut_confier`, `note_occupant`, `modifie_le`, lus un à un (#727)<br>`BailArrivantOut` sans `locataire_cle`, `acces_par_le_conseil`, `bienvenue_publiee`, `date_entree_connue`, `arrivee_ancienne`, lus un à un (#727)<br>`BailOut` sans `locataire_cle`, `date_entree_connue`, lus un à un (#727)<br>`EtatReglement` sans `avertissement_question`, lus un à un (#727)<br>`NotificationRead` sans `etiquettes`, lus un à un (#727)<br>`TicketRead` sans `nombre_suites`, `a_la_main`, `prestataires_en_main`, lus un à un (#727)<br>`UserRead` sans `regle_autres_batiments_mail`, `telemetrie_a_demander`, lus un à un (#727) |
| Écartées, dépréciées et jamais appelées | `/ecrans`, `/ecrans/{ecran_id}`, `/ecrans/moi/affiches`, `/ecrans/moi/affiches/{affiche_id}/images/{rang}`, `/acces/admin/{type_cle}/export.csv` |
