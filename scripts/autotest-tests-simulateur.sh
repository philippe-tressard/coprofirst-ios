#!/bin/bash
# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
#
# autotest-tests-simulateur.sh — l'autotest de scripts/tests-simulateur.sh, qui le
# SOURCE pour `--autotest` (il emploie ses fonctions) : un faux xcodebuild, qui sert
# aussi de faux xcrun, et les familles de cas, une par fichier sous ce lanceur (#675).
#
#   - ici, la décision d'un passage, rejouée dans ce processus (`scenario`) : relance
#     permise, refusée, ratée, INCONNU (#50) ; l'app jamais lancée, simulateur redémarré (#591) ;
#     simulateur démarré avant le build (#48) ; passage qui ne joue rien (#96) ; filtre qui ne
#     joue rien quand un autre joue, fichier de test absent du projet Xcode (#170) ; système joué
#     et celui de la CI nommés au résumé (#287) ; poste gardé éveillé, et sa veille dite au
#     résumé — un rouge sous veille INCONNU (#322) ; la limite par test posée, et un xcodebuild
#     muet coupé, INCONNU, son test nommé (#457) ; un passage coupé avant l'échéance du job,
#     INCONNU, son test nommé ; en CI sans échéance, rien de joué, INCONNU (#523) ;
#   - autotest-produits-tests.sh : un build pour six lots (#408) — le build seul, les produits
#     reçus, absents, mêlés ou d'un autre Xcode, et un build muet INCONNU (#469) ;
#   - autotest-verrou-simulateur.sh : de vrais passages, chacun dans son processus (`passage`) —
#     deux en même temps, verrou orphelin ou sans fiche, arrêt par le pid, CI, lanceur,
#     extinction du simulateur (#108) ; le verrou commun du poste (#255) ;
#   - autotest-gestes-simulateur.sh : Xcode non prêt, simctl muet, résultats refusés (#658, #663).
#
# Un contrôle qui ne refuse rien ne prouve rien : chaque cas a été vu rouge en
# retirant la ligne qu'il éprouve.

# Les familles à part, chacune dans son fichier : « fichier fonction », sourcées ici et jouées
# dans cet ordre après les décisions (#469, #658, #675). Les aides du verrou (`passage`, `fin`…)
# servent aussi aux gestes : le verrou passe avant eux.
FAMILLES_AUTOTEST=(
  "scripts/autotest-produits-tests.sh autotest_produits"
  "scripts/autotest-verrou-simulateur.sh autotest_verrou"
  "scripts/autotest-gestes-simulateur.sh autotest_gestes"
)
for famille in "${FAMILLES_AUTOTEST[@]}"; do source "${famille%% *}"; done
unset famille

autotest() {
  local d rate=0
  d=$(mktemp -d) || return 2
  # Le dossier ne survit pas à l'autotest, même interrompu.
  trap "rm -rf '$d'" EXIT
  # Une échéance lointaine (#523) : en CI (job « Dépôt »), sans elle, chaque passage serait INCONNU.
  export ECHEANCE_JOB=$(( $(date +%s) + 2 * 86400 ))
  cat > "$d/faux" <<'FAUX'
#!/bin/bash
echo "$*" >> "$FAUX_DOSSIER/appels"
case "$1" in
  test)
    cat "$FAUX_DOSSIER/journal"
    # Le poste s'endort pendant ce passage (#322) : une veille au journal d'alimentation.
    [ ! -f "$FAUX_DOSSIER/endormir" ] \
      || printf '%s Sleep  Entering Sleep state due to Maintenance Sleep 923 secs\n' "$(date '+%Y-%m-%d %H:%M:%S %z')" \
        > "$FAUX_DOSSIER/pmset"
    # Un passage qui dure : retenu tant que le fichier existe, son pid dit pour l'arrêt.
    echo $$ > "$FAUX_DOSSIER/pid-test"
    while [ -f "$FAUX_DOSSIER/retenir" ] || [ -f "$FAUX_DOSSIER/geler" ]; do sleep 0.1; done
    exit "$(cat "$FAUX_DOSSIER/sortie-test")" ;;
  test-without-building) exit "$(cat "$FAUX_DOSSIER/sortie-relance")" ;;
  # Un build pour six lots (#408) : la version de Xcode, et le build seul.
  -version) printf 'Xcode 26.6\nBuild version 17F00\n' ;;
  # Le premier lancement d'Xcode (#658) : fait, sauf si l'essai en pose le statut.
  -checkFirstLaunchStatus) exit "$(cat "$FAUX_DOSSIER/premier-lancement" 2>/dev/null || echo 0)" ;;
  build-for-testing)
    cat "$FAUX_DOSSIER/journal-build" 2>/dev/null
    # Un build qui gèle sans un mot (#469), retenu tant que le fichier existe.
    while [ -f "$FAUX_DOSSIER/geler-build" ]; do sleep 0.1; done
    exit 0 ;;
  simctl)
    # Un simctl sans réponse (#658), tant que le fichier existe.
    while [ -f "$FAUX_DOSSIER/geler-simctl-$2" ]; do sleep 0.1; done
    case "$2" in
      list)
        # `list devices -j` : la liste du système joué (#287), si l'essai en pose une.
        if [ "${4:-}" = -j ]; then cat "$FAUX_DOSSIER/liste.json" 2>/dev/null; exit 0; fi
        [ ! -f "$FAUX_DOSSIER/deja-demarre" ] || echo "    iPhone (X) (Booted)" ;;
      bootstatus) [ ! -f "$FAUX_DOSSIER/demarrage-rate" ] || exit 1 ;;
      # Les apps installées (#328) : une d'Apple, et celles du projet que l'essai pose.
      listapps)
        [ ! -f "$FAUX_DOSSIER/listapps-ratee" ] || exit 1
        echo '        CFBundleIdentifier = "com.apple.Bridge";'
        sed 's/.*/        CFBundleIdentifier = "&";/' "$FAUX_DOSSIER/installees" 2>/dev/null ;;
      uninstall)
        [ -f "$FAUX_DOSSIER/desinstallation-ratee" ] || [ ! -f "$FAUX_DOSSIER/installees" ] \
          || { grep -vx "$4" "$FAUX_DOSSIER/installees" > "$FAUX_DOSSIER/reste"; mv "$FAUX_DOSSIER/reste" "$FAUX_DOSSIER/installees"; } ;;
      # Le journal du simulateur : l'empreinte que l'app y a dite (#328).
      spawn) cat "$FAUX_DOSSIER/journal-app" 2>/dev/null ;;
    esac
    exit 0 ;;
  xcresulttool)
    case "$*" in
      *"test-results tests"*) f=arbre.json ;;
      *relance.xcresult*) f=resume-relance.json ;;
      *) f=resume.json ;;
    esac
    [ -f "$FAUX_DOSSIER/$f" ] && cat "$FAUX_DOSSIER/$f" ;;
  *) exit 1 ;;
esac
FAUX
  chmod +x "$d/faux"
  # Le faux caffeinate (#322) : il dit ses arguments, et rend la main.
  printf '#!/bin/bash\necho "$*" >> "$FAUX_DOSSIER/cafeine-appels"\n' > "$d/cafeine"
  chmod +x "$d/cafeine"
  # La veille du poste : éteinte par défaut, allumée par les seuls essais qui l'éprouvent.
  local veille=non cafeine=$d/cafeine
  local perte='Failed to get matching snapshots: Lost connection to the application (pid 22209).'
  local acces='{"targetName":"CoproFirstUITests","testIdentifierString":"AccesUITests/testSignalerPerduPuisDeclarer()","failureText":"'$perte'","testName":"t"}'
  local assertion='{"targetName":"CoproFirstUITests","testIdentifierString":"AffairesUITests/testUn()","failureText":"XCTAssertTrue failed","testName":"t"}'
  local vert='{"result":"Passed","failedTests":0,"passedTests":1,"testFailures":[]}'
  local vide='{"result":"Passed","failedTests":0,"passedTests":0,"testFailures":[]}'
  # Le résumé réel d'un passage qui n'a rien joué (11/11/2026, deux filtres en un argument).
  local rien='{"result":"unknown","failedTests":0,"passedTests":0,"skippedTests":0,"totalTestCount":0,"testFailures":[]}'
  # Un projet Xcode et ses sources de test, factices : le contrôle « hors projet » (#170).
  mkdir -p "$d/projet" "$d/sources/CoproFirstTests"
  touch "$d/sources/CoproFirstTests/AccesTests.swift"
  echo '7E7 /* AccesTests.swift */ = {isa = PBXFileReference; path = AccesTests.swift; };' > "$d/projet/project.pbxproj"
  # Les arguments de `passer` : les filtres d'un passage partiel (vide par défaut).
  local args=()
  # Le journal du 1er passage, s'il n'est pas celui d'un test démarré.
  local journal_essai=""
  # $1 nom, $2 sortie du 1er passage, $3 résumé JSON (vide : illisible), $4 sortie de
  # la relance, $5 sortie attendue, $6 relance attendue (oui/non), $7 résumé de la relance
  scenario() {
    rm -f "$d/appels" "$d/resume.json" "$d/resume-relance.json" "$d/resume.md" "$d/cafeine-appels"
    : > "$d/pmset"
    [ -z "${7:-}" ] || echo "$7" > "$d/resume-relance.json"
    if [ -n "$journal_essai" ]; then printf '%s\n' "$journal_essai" > "$d/journal"
    else printf "Test Case '-[CoproFirstUITests.AccesUITests testSignalerPerduPuisDeclarer]' started.\n" > "$d/journal"; fi
    echo "$2" > "$d/sortie-test"
    echo "$4" > "$d/sortie-relance"
    [ -z "$3" ] || echo "$3" > "$d/resume.json"
    local sortie relancee=non
    FAUX_DOSSIER=$d XCODEBUILD=$d/faux XCRUN=$d/faux MESURER=0 DESTINATION='platform=iOS Simulator,id=X' \
      RESULTATS=$d/r GITHUB_STEP_SUMMARY=$d/resume.md PROJET=$d/projet SOURCES_TESTS=$d/sources \
      VEILLE_DU_POSTE=$veille CAFEINE=$cafeine PMSET_JOURNAL=$d/pmset passer ${args[@]+"${args[@]}"} > "$d/sortie.txt" 2>&1
    sortie=$?
    grep -q '^test-without-building' "$d/appels" 2>/dev/null && relancee=oui
    if [ "$sortie" != "$5" ] || [ "$relancee" != "$6" ]; then
      echo "❌ $1 : sortie $sortie (attendu $5), relance $relancee (attendu $6)"; rate=$((rate + 1))
    fi
  }
  scenario "vert d'emblée" 0 "$vert" 0 0 non
  grep -q '^Tests joués : 1 passé' "$d/resume.md" \
    || { echo "❌ le compte des tests joués ne se dit pas au résumé"; rate=$((rate + 1)); }
  # Chaque test sous sa limite (#457) : l'option retirée, un test figé tiendrait le lot entier.
  grep -q '^test .*-test-timeouts-enabled YES -default-test-execution-time-allowance 2400 -maximum-test-execution-time-allowance 2400' \
    "$d/appels" || { echo "❌ le passage ne pose pas la limite par test (#457)"; rate=$((rate + 1)); }
  # Le système joué et celui de la CI se disent au résumé (#287) ; illisible : INCONNU, dit.
  grep -q '^Système : INCONNU — la version jouée ne se lit pas' "$d/resume.md" \
    || { echo "❌ un système illisible ne se dit pas INCONNU au résumé"; rate=$((rate + 1)); }
  echo '{"devices":{"com.apple.CoreSimulator.SimRuntime.iOS-27-2":[{"udid":"X","name":"iPhone 18 Pro"}]}}' \
    > "$d/liste.json"
  scenario "vert sous 27.2" 0 "$vert" 0 0 non
  grep -q "^Système : iOS 27.2 joué ; la CI joue $(sed -n 's/^OS_SIMULATEUR_CI=//p' outillage.env) — un vert ici ne vaut pas" \
    "$d/resume.md" || { echo "❌ le résumé ne nomme pas le système joué et celui de la CI"; rate=$((rate + 1)); }
  rm -f "$d/liste.json"
  # Le binaire JOUÉ doit être celui du source (#328) : son empreinte compilée, imprimée au
  # chargement du paquet, contre celle des sources. Périmé ou muet : INCONNU, jamais vert.
  local suite="Test Suite 'CoproFirstUITests.xctest' started" juste juste_app
  juste=$(python3 -I scripts/empreinte_tests.py ecrire)
  # L'app dit la sienne au journal du simulateur, juste par défaut (#328).
  juste_app=$(sed -n 's/.*valeur = "\([0-9a-f]*\)".*/\1/p' CoproFirst/Donnees/EmpreinteApp.swift)
  echo "CoproFirst: Empreinte de l'app jouée : $juste_app" > "$d/journal-app"
  journal_essai="$suite"$'\n'"Empreinte des tests jouée : $juste"
  scenario "binaire joué = source : vert" 0 "$vert" 0 0 non
  grep -q "^Binaire joué : celui du source (empreinte $juste)" "$d/resume.md" \
    || { echo "❌ le binaire joué ne se dit pas au résumé"; rate=$((rate + 1)); }
  journal_essai="$suite"$'\n'"Empreinte des tests jouée : 0123456789abcdef"
  scenario "binaire périmé : INCONNU" 0 "$vert" 0 2 non
  grep -q '^Binaire joué : INCONNU — binaire joué 0123456789abcdef' "$d/resume.md" \
    || { echo "❌ un binaire périmé ne se dit pas INCONNU au résumé"; rate=$((rate + 1)); }
  journal_essai="$suite"
  scenario "binaire muet : INCONNU" 0 "$vert" 0 2 non
  # Un rouge aussi : périmé, il est INCONNU et ne se relance pas — la relance rejouerait le
  # même binaire ; joué sur le source, il reste rouge (#328).
  journal_essai="$suite"$'\n'"Empreinte des tests jouée : 0123456789abcdef"
  scenario "rouge sur un binaire périmé : INCONNU, sans relance" 65 \
    '{"result":"Failed","failedTests":1,"testFailures":['"$acces"']}' 0 2 non "$vert"
  journal_essai="$suite"$'\n'"Empreinte des tests jouée : $juste"
  scenario "rouge sur le binaire du source : rouge" 65 \
    '{"result":"Failed","failedTests":1,"testFailures":['"$assertion"']}' 0 65 non
  # L'APP jouée aussi (#328) : périmée ou muette, INCONNU ; celle du source se dit au résumé.
  scenario "app jouée = source : vert" 0 "$vert" 0 0 non
  grep -q "^App jouée : celle du source (empreinte $juste_app)" "$d/resume.md" \
    || { echo "❌ l'app jouée ne se dit pas au résumé"; rate=$((rate + 1)); }
  echo "CoproFirst: Empreinte de l'app jouée : 0123456789abcdef" > "$d/journal-app"
  scenario "app périmée : INCONNU" 0 "$vert" 0 2 non
  : > "$d/journal-app"
  scenario "app muette : INCONNU" 0 "$vert" 0 2 non
  echo "CoproFirst: Empreinte de l'app jouée : $juste_app" > "$d/journal-app"
  journal_essai=""
  # Ni l'app ni le runner d'un passage d'avant (#328) : désinstallés AVANT le build ; s'il
  # en reste un, ou si la liste ne se lit pas, INCONNU et rien ne se joue.
  printf 'fr.coprofirst.app\nfr.coprofirst.app.uitests.xctrunner\n' > "$d/installees"
  scenario "apps d'avant désinstallées : vert" 0 "$vert" 0 0 non
  [ "$(sed -n '/^simctl uninstall/p; /^test /q' "$d/appels" | grep -c '^simctl uninstall X fr\.coprofirst\.app')" = 2 ] \
    || { echo "❌ l'app et le runner ne sont pas désinstallés avant le build"; rate=$((rate + 1)); }
  printf 'fr.coprofirst.app\n' > "$d/installees"
  touch "$d/desinstallation-ratee"
  scenario "désinstallation ratée : INCONNU" 0 "$vert" 0 2 non
  ! grep -q '^test ' "$d/appels" || { echo "❌ un passage joue malgré une app restée"; rate=$((rate + 1)); }
  rm -f "$d/desinstallation-ratee" "$d/installees"
  touch "$d/listapps-ratee"
  scenario "apps illisibles : INCONNU" 0 "$vert" 0 2 non
  rm -f "$d/listapps-ratee"
  # Le poste gardé éveillé, et sa veille dite au résumé quand même (#322) ; en CI, rien.
  if grep -q 'Veille du poste' "$d/resume.md" || [ -f "$d/cafeine-appels" ]; then
    echo "❌ la veille du poste se lit, ou caffeinate se lance, en CI"; rate=$((rate + 1))
  fi
  veille=oui
  scenario "poste éveillé, sans veille : vert" 0 "$vert" 0 0 non
  # Le faux caffeinate tourne en arrière-plan : son appel s'écrit parfois après la fin du
  # passage (1 essai sur 5 rouge au poste) — on l'attend, 5 s au plus.
  for _ in $(seq 50); do [ -s "$d/cafeine-appels" ] && break; sleep 0.1; done
  if ! grep -qx -- '-i -s -w [0-9]*' "$d/cafeine-appels" 2>/dev/null \
      || ! grep -q '^Veille du poste : aucune pendant le passage' "$d/resume.md"; then
    echo "❌ le poste n'est pas gardé éveillé, ou l'absence de veille ne se dit pas"; rate=$((rate + 1))
  fi
  touch "$d/endormir"
  scenario "veille pendant un passage vert : vert, dite" 0 "$vert" 0 0 non
  grep -q '^\*\*Veille du poste (#322)\*\* : 1 veille(s) .*923 s.*vert malgré elle' "$d/resume.md" \
    || { echo "❌ une veille pendant un passage vert ne se dit pas"; rate=$((rate + 1)); }
  scenario "veille pendant un rouge : INCONNU, dit" 65 '{"result":"Failed","failedTests":1,"testFailures":['"$assertion"']}' 0 65 non
  grep -q 'ce rouge est INCONNU, pas un défaut du test' "$d/resume.md" \
    || { echo "❌ un rouge sous veille accuse le test"; rate=$((rate + 1)); }
  rm -f "$d/endormir"
  cafeine=$d/absent
  scenario "caffeinate absent : dit" 0 "$vert" 0 0 non
  grep -q "^Veille du poste : rien ne l'empêche" "$d/resume.md" \
    || { echo "❌ un poste que rien ne garde éveillé ne le dit pas"; rate=$((rate + 1)); }
  veille=non cafeine=$d/cafeine
  # Sortie 0 ne suffit pas : un passage qui n'a rien joué n'est pas vert (#96).
  scenario "passage qui ne joue rien : INCONNU" 0 "$rien" 0 2 non
  grep -q '^Tests joués : INCONNU : aucun test joué' "$d/resume.md" \
    || { echo "❌ le passage vide ne se dit pas au résumé"; rate=$((rate + 1)); }
  scenario "passage vert au résumé illisible : INCONNU" 0 "" 0 2 non
  # CHAQUE filtre doit avoir joué : le passage du 11/11/2026, une classe d'interface absente
  # du projet, verte sur les tests unitaires de l'autre filtre (#170).
  local unitaire='{"name":"CoproFirstTests","nodeType":"Unit test bundle","children":[{"name":"lesDeuxMenusSontInscrits()","nodeIdentifier":"lesDeuxMenusSontInscrits()","nodeType":"Test Case","result":"Passed"}]}'
  local pieces='{"name":"CoproFirstUITests","nodeType":"UI test bundle","children":[{"name":"PiecesJointesUITests","nodeType":"Test Suite","children":[{"name":"testX()","nodeIdentifier":"PiecesJointesUITests/testX()","nodeType":"Test Case","result":"Passed"}]}]}'
  args=(-only-testing:CoproFirstTests -only-testing:CoproFirstUITests/PiecesJointesUITests)
  echo '{"testNodes":[{"name":"CoproFirst","nodeType":"Test Plan","children":['"$unitaire"']}]}' > "$d/arbre.json"
  scenario "un filtre sur deux reste vide : INCONNU" 0 "$vert" 0 2 non
  grep -q '^Filtres : INCONNU : 1 filtre(s) sur 2 .*CoproFirstUITests/PiecesJointesUITests' "$d/resume.md" \
    || { echo "❌ le filtre resté vide ne se nomme pas au résumé"; rate=$((rate + 1)); }
  args=(-only-testing CoproFirstTests -only-testing CoproFirstUITests/PiecesJointesUITests)
  scenario "un filtre sur deux reste vide, filtres en deux arguments : INCONNU" 0 "$vert" 0 2 non
  echo '{"testNodes":[{"name":"CoproFirst","nodeType":"Test Plan","children":['"$unitaire,$pieces"']}]}' > "$d/arbre.json"
  scenario "chaque filtre a joué : vert" 0 "$vert" 0 0 non
  grep -q '^Filtres : chaque filtre a joué' "$d/resume.md" \
    || { echo "❌ le compte par filtre ne se dit pas au résumé"; rate=$((rate + 1)); }
  rm -f "$d/arbre.json"
  scenario "filtres et arbre illisible : INCONNU" 0 "$vert" 0 2 non
  args=()
  # Un fichier de test absent du projet Xcode : rien ne se construit ni ne joue (#170).
  touch "$d/sources/CoproFirstTests/PiecesJointesTests.swift"
  scenario "fichier de test hors projet : INCONNU" 0 "$vert" 0 2 non
  if grep -q '^test' "$d/appels" 2>/dev/null \
      || ! grep -q 'absent(s) du projet Xcode : .*PiecesJointesTests.swift' "$d/resume.md"; then
    echo "❌ un fichier hors projet laisse jouer les tests, ou ne se nomme pas"; rate=$((rate + 1))
  fi
  rm -f "$d/sources/CoproFirstTests/PiecesJointesTests.swift"
  mv "$d/projet" "$d/projet-cache"
  scenario "projet Xcode absent : INCONNU" 0 "$vert" 0 2 non
  mv "$d/projet-cache" "$d/projet"
  scenario "perte de connexion, relance verte" 65 '{"result":"Failed","failedTests":1,"testFailures":['"$acces"']}' 0 0 oui "$vert"
  if ! grep -q -- '-only-testing:CoproFirstUITests/AccesUITests/testSignalerPerduPuisDeclarer' "$d/appels" \
      || ! grep -q 'Relance déclarée' "$d/resume.md" || ! grep -q '::warning' "$d/sortie.txt"; then
    echo "❌ la relance ne vise pas le seul test tombé, ou ne se déclare pas"; rate=$((rate + 1))
  fi
  # Un xcodebuild qui gèle sans un mot (#457) : coupé au silence, INCONNU, le test nommé, et
  # sans la relance que ce résumé ouvrirait. Le gel lâché au bout de 20 s : sans la coupure, ce
  # cas rougit au lieu de figer l'autotest.
  local sans_gel=$journal_essai
  journal_essai+=$'\n'"Test Case '-[CoproFirstUITests.AccesUITests testSignalerPerduPuisDeclarer]' started."
  local gardien
  touch "$d/geler"; (sleep 20; rm -f "$d/geler") > /dev/null 2>&1 & gardien=$!
  SILENCE_MAX=1 scenario "xcodebuild muet : INCONNU, sans relance" 65 \
    '{"result":"Failed","failedTests":1,"testFailures":['"$acces"']}' 0 2 non "$vert"
  pkill -P "$gardien" 2>/dev/null; kill "$gardien" 2>/dev/null; rm -f "$d/geler"; journal_essai=$sans_gel
  grep -q '^\*\*xcodebuild muet (#457)\*\* : aucune sortie en 1 s, coupé — dernier test commencé : `AccesUITests/testSignalerPerduPuisDeclarer`' \
    "$d/resume.md" || { echo "❌ un xcodebuild muet ne se coupe pas, ou ne nomme pas son test (#457)"; rate=$((rate + 1)); }
  # Un passage qui atteint l'échéance du job (#523) : coupé avant que GitHub ne coupe le job,
  # INCONNU, le test nommé, sans relance. Le gel n'est pas muet ici (SILENCE_MAX d'un jour) :
  # seule l'échéance — 1 s, marge nulle — le coupe.
  journal_essai+=$'\n'"Test Case '-[CoproFirstUITests.SondageUITests testUnVoteAPreciserCommenteSousLaCharte]' started."
  touch "$d/geler"; (sleep 20; rm -f "$d/geler") > /dev/null 2>&1 & gardien=$!
  ECHEANCE_JOB=$(( $(date +%s) + 1 )) MARGE_JOB=0 SILENCE_MAX=86400 scenario "échéance du job : INCONNU, sans relance" 65 \
    '{"result":"Failed","failedTests":1,"testFailures":['"$acces"']}' 0 2 non "$vert"
  pkill -P "$gardien" 2>/dev/null; kill "$gardien" 2>/dev/null; rm -f "$d/geler"; journal_essai=$sans_gel
  grep -q '^\*\*Échéance du job (#523)\*\* : coupé avant la limite du job.* — dernier test commencé : `SondageUITests/testUnVoteAPreciserCommenteSousLaCharte`' \
    "$d/resume.md" || { echo "❌ un passage n'est pas coupé avant l'échéance du job, ou ne nomme pas son test (#523)"; rate=$((rate + 1)); }
  # En CI sans échéance : rien ne se joue, INCONNU — une borne d'un jour laisserait GitHub couper.
  GITHUB_ACTIONS=true ECHEANCE_JOB= scenario "CI sans échéance : INCONNU" 0 "$vert" 0 2 non
  grep -q '^\*\*Échéance du job (#523)\*\* : ❓ INCONNU : ECHEANCE_JOB absente en CI' "$d/resume.md" && ! grep -q 'INCONNU (#663)' "$d/resume.md" \
    || { echo "❌ en CI sans échéance : pas INCONNU (#523), ou imputé aux résultats (#663)"; rate=$((rate + 1)); }
  scenario "perte de connexion, relance rouge" 65 '{"result":"Failed","failedTests":1,"testFailures":['"$acces"']}' 65 65 oui
  scenario "relance qui ne joue rien : rouge" 65 '{"result":"Failed","failedTests":1,"testFailures":['"$acces"']}' 0 1 oui "$vide"
  scenario "résumé de la relance illisible : rouge" 65 '{"result":"Failed","failedTests":1,"testFailures":['"$acces"']}' 0 1 oui
  # #806 : la suite d'un lancement expiré se relance avec lui — si le journal du passage la montre
  # juste derrière ; sans lui, elle reste rouge.
  local expire="Failed to launch <app> via Xcode: Timed out while launching application via Xcode."
  local signal="Failed to get launch progress for <app>: Failed to send signal 19 to process 7096: 3"
  local un='{"targetName":"CoproFirstUITests","testIdentifierString":"AccesUITests/testUn()","failureText":"'$expire'","testName":"t"}'
  local deux='{"targetName":"CoproFirstUITests","testIdentifierString":"AccesUITests/testDeux()","failureText":"'$signal'","testName":"t"}'
  local avant=$journal_essai cas="Test Case '-[CoproFirstUITests.AccesUITests"
  journal_essai="$cas testUn]' started."$'\n'"    t =     1.00s     Tap"$'\n'"$expire"$'\n'"$cas testDeux]' started."$'\n'"$signal"
  scenario "suite d'un lancement expiré : relancée avec lui" 65 '{"result":"Failed","failedTests":2,"testFailures":['"$un,$deux"']}' 0 0 oui \
    '{"result":"Passed","passedTests":2,"failedTests":0}'
  journal_essai="$cas testDeux]' started."$'\n'"$signal"
  scenario "signal 19 seul : rouge" 65 '{"result":"Failed","failedTests":1,"testFailures":['"$deux"']}' 0 65 non
  journal_essai=$avant
  # Aucune cause du runner (#856) : en CI, le test tombé se rejoue seul et se consigne ; une 3e chute, un
  # registre muet, ou le poste (sans jeton, l'essai d'au-dessus) : rouge.
  local tombe='{"result":"Failed","failedTests":1,"testFailures":['"$assertion"']}'
  printf '#!/bin/bash\n[ -f "$FAUX_DOSSIER/registre" ] && cat "$FAUX_DOSSIER/registre"\n' > "$d/gh"
  chmod +x "$d/gh"
  export INSTABLES=$d/instables
  JETON_REGISTRE=x PATH=$d:$PATH GITHUB_REPOSITORY=x/y scenario "test instable, registre muet : rouge" 65 "$tombe" 0 65 non "$vert"
  echo '{"artifacts":[]}' > "$d/registre"
  JETON_REGISTRE=x PATH=$d:$PATH GITHUB_REPOSITORY=x/y scenario "test instable rejoué rouge : rouge" 65 "$tombe" 65 65 oui "$vert"
  [ ! -d "$INSTABLES" ] || { echo "❌ un test resté rouge au rejeu se consigne instable (#856)"; rate=$((rate + 1)); }
  JETON_REGISTRE=x PATH=$d:$PATH GITHUB_REPOSITORY=x/y scenario "test instable rejoué vert : vert" 65 "$tombe" 0 0 oui "$vert"
  grep -q '^test-without-building .*-only-testing:CoproFirstUITests/AffairesUITests/testUn ' "$d/appels" \
    && [ -f "$INSTABLES/instable-AffairesUITests.testUn/tests.log" ] \
    || { echo "❌ le test instable ne se rejoue pas seul, ou ne se consigne pas (#856)"; rate=$((rate + 1)); }
  local jour; jour=$(date -u '+%Y-%m-%dT%H:%M:%SZ')
  echo '{"artifacts":[{"created_at":"'"$jour"'"},{"created_at":"'"$jour"'"}]}' > "$d/registre"
  JETON_REGISTRE=x PATH=$d:$PATH GITHUB_REPOSITORY=x/y scenario "test instable à sa 3e chute : rouge" 65 "$tombe" 0 65 non "$vert"
  unset INSTABLES
  scenario "une assertion : pas de relance" 65 '{"result":"Failed","failedTests":2,"testFailures":['"$acces,$assertion"']}' 0 65 non
  scenario "résumé illisible : INCONNU" 65 "" 0 65 non
  # Le runner jamais initialisé, aucun test joué (#50, 19/11/2026) : le passage rejoué une
  # fois, sans rebuild, déclaré ; et plus aucune relance ensuite.
  journal_essai='CoproFirstUITests-Runner (21345) encountered an error (The test runner failed to initialize for UI testing. (Underlying Error: Timed out waiting for AX loaded notification))'
  scenario "runner jamais initialisé : passage rejoué, vert" 65 "$vert" 0 0 oui
  if [ "$(grep -c '^test-without-building' "$d/appels")" != 1 ] \
      || ! grep -q 'Relance déclarée (#50, #591).*runner de tests jamais initialisé (Timed out waiting for AX' "$d/resume.md"; then
    echo "❌ le runner jamais initialisé ne rejoue pas le passage une fois, déclaré"; rate=$((rate + 1))
  fi
  scenario "runner jamais initialisé, puis une perte : pas de seconde relance" 65 \
    '{"result":"Failed","failedTests":1,"testFailures":['"$acces"']}' 65 65 oui
  if [ "$(grep -c '^test-without-building' "$d/appels")" != 1 ] || ! grep -q '^Relance : aucune de plus' "$d/resume.md"; then
    echo "❌ une seconde relance suit celle du démarrage"; rate=$((rate + 1))
  fi
  # L'app jamais lancée, le dernier test muet et coupé au silence (#591, 12/12/2026) : rejoué une
  # fois, simulateur éteint puis redémarré avant la relance — jamais coupé à l'échéance du job.
  journal_essai=$(python3 -I scripts/demarrage_runner.py --extrait-591)
  scenario "app jamais lancée, coupé au silence : passage rejoué, vert" 65 "$vert" 0 0 oui
  if ! grep -A3 '^simctl shutdown X' "$d/appels" | grep -q '^simctl bootstatus X -b' \
      || [ "$(grep -n '^simctl shutdown X' "$d/appels" | cut -d: -f1)" -gt "$(grep -n '^test-without-building' "$d/appels" | cut -d: -f1)" ] \
      || ! grep -q "Relance déclarée (#50, #591).*l'app ne s'est jamais lancée" "$d/resume.md"; then
    echo "❌ l'app jamais lancée ne rejoue pas le passage, simulateur redémarré, déclaré (#591)"; rate=$((rate + 1))
  fi
  # Coupé à l'échéance du job, le même passage n'est pas rejoué : le budget est épuisé.
  journal_essai=${journal_essai%%'** BUILD INTERRUPTED **'*}
  touch "$d/geler"; (sleep 20; rm -f "$d/geler") > /dev/null 2>&1 & gardien=$!
  ECHEANCE_JOB=$(( $(date +%s) + 1 )) MARGE_JOB=0 SILENCE_MAX=86400 \
    scenario "app jamais lancée, coupé à l'échéance du job : INCONNU, sans relance" 65 "$vert" 0 2 non
  pkill -P "$gardien" 2>/dev/null; kill "$gardien" 2>/dev/null; rm -f "$d/geler"
  journal_essai=""
  # L'échauffement tombé (#808) : dit et annoté, le lot reste vert ; un vrai test tombé après lui garde
  # sa décision — relancé seul sur une cause déclarée, rouge sinon.
  journal_essai=$(python3 -I scripts/echauffement.py --extrait-tombe)
  scenario "échauffement tombé seul : vert, dit" 0 "$vert" 0 0 non
  if ! grep -q '^\*\*Échauffement tombé\*\*' "$d/resume.md" || ! grep -q '^::warning title=Échauffement tombé' "$d/sortie.txt"; then
    echo "❌ un échauffement tombé ne se voit pas (#808)"; rate=$((rate + 1))
  fi
  scenario "échauffement et un vrai test tombés : rouge" 65 \
    '{"result":"Failed","failedTests":1,"expectedFailures":1,"testFailures":['"$assertion"']}' 0 65 non
  scenario "échauffement tombé, un vrai test sur une cause déclarée : relancé seul" 65 \
    '{"result":"Failed","failedTests":1,"expectedFailures":1,"testFailures":['"$acces"']}' 0 0 oui "$vert"
  if grep '^test-without-building' "$d/appels" | grep -q AAEchauffement; then
    echo "❌ la relance rejoue l'échauffement (#808)"; rate=$((rate + 1))
  fi
  journal_essai=""
  # Le simulateur se démarre AVANT le build et les tests (#48) ; non confirmé, rien ne joue.
  # Avant de le démarrer, son état se lit : un passage n'éteint que ce qu'il a démarré.
  scenario "vert d'emblée, démarrage d'abord" 0 "$vert" 0 0 non
  # La lecture du système (`simctl list devices -j`, #287) ne compte pas dans l'ordre, ni la
  # désinstallation (#328), éprouvée à part.
  local ordre
  ordre=$(grep -vE ' -j$|^simctl (listapps|uninstall) ' "$d/appels")
  if [ "$(sed -n 1p <<< "$ordre")" != "simctl list devices booted" ] \
      || [ "$(sed -n 2p <<< "$ordre")" != "simctl bootstatus X -b" ] \
      || ! sed -n 3p <<< "$ordre" | grep -q '^test '; then
    echo "❌ le simulateur n'est pas démarré avant le build et les tests"; rate=$((rate + 1))
  fi
  touch "$d/demarrage-rate"
  scenario "démarrage non confirmé : INCONNU" 0 "" 0 1 non
  if grep -q '^test' "$d/appels"; then
    echo "❌ des tests joués sur un simulateur au démarrage non confirmé"; rate=$((rate + 1))
  fi
  rm -f "$d/demarrage-rate"

  # Les familles sourcées, dans l'ordre de la liste (#675). Un morceau posé à côté sans être
  # déclaré ne jouerait jamais : la liste se compare au dossier. Une famille déclarée sans sa
  # fonction rougit — bash dirait « command not found » et passerait au cas suivant.
  local famille f
  for f in scripts/autotest-*.sh; do
    [ "$f" = scripts/autotest-tests-simulateur.sh ] || [[ " ${FAMILLES_AUTOTEST[*]} " == *" $f "* ]] \
      || { echo "❌ $f n'est pas déclaré dans FAMILLES_AUTOTEST : ses cas ne jouent pas"; rate=$((rate + 1)); }
  done
  for famille in "${FAMILLES_AUTOTEST[@]}"; do
    declare -F "${famille##* }" > /dev/null || { echo "❌ ${famille%% *} ne définit pas ${famille##* }"; rate=$((rate + 1)); continue; }
    "${famille##* }"
  done
  rm -rf "${d:?}"
  [ "$rate" -eq 0 ] && echo "✅ tests-simulateur : autotest" && return 0
  return 1
}
