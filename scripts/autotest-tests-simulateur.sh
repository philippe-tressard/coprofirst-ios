#!/bin/bash
# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
#
# autotest-tests-simulateur.sh — l'autotest de scripts/tests-simulateur.sh, qui le
# SOURCE pour `--autotest` (il emploie ses fonctions) : un faux xcodebuild, qui sert
# aussi de faux xcrun, et deux familles de cas.
#
#   - la décision d'un passage, rejouée dans ce processus (`scenario`) : relance
#     permise, refusée, ratée, INCONNU (#50) ; l'app jamais lancée, simulateur redémarré (#591) ; simulateur démarré avant le build
#     (#48) ; passage qui ne joue rien (#96) ; filtre qui ne joue rien quand un autre
#     joue, fichier de test absent du projet Xcode (#170) ; système joué et celui de la
#     CI nommés au résumé (#287) ; poste gardé éveillé, et sa veille dite au résumé — un
#     rouge sous veille INCONNU (#322) ;
#   - de vrais passages, chacun dans son processus (`passage`) : deux en même temps,
#     verrou orphelin ou sans fiche, arrêt par le pid, CI, lanceur, extinction du
#     simulateur (#108) ; le verrou commun du poste pris d'abord, ni repris s'il est
#     tenu, ni en CI, et son absence dite (#255) ;
#   - un build pour six lots (#408) : le build seul, les produits reçus, absents, mêlés ou
#     d'un autre Xcode, et un build muet INCONNU (#469) — dans scripts/autotest-produits-tests.sh,
#     sourcé ici ;
#   - la limite par test posée, et un xcodebuild muet coupé, INCONNU, son test nommé (#457) ;
#   - un passage coupé avant l'échéance du job, INCONNU, son test nommé ; en CI sans échéance,
#     rien de joué, INCONNU (#523) ; Xcode non prêt, simctl muet (#658, autotest-gestes-simulateur.sh).
#
# Un contrôle qui ne refuse rien ne prouve rien : chaque cas a été vu rouge en
# retirant la ligne qu'il éprouve.

# Le build pour six lots et ses produits (#408, #469) : un morceau à part, sourcé.
source scripts/autotest-produits-tests.sh
source scripts/autotest-gestes-simulateur.sh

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

  autotest_produits

  # ── Le verrou, l'arrêt et l'extinction : de vrais passages, chacun dans son processus ──
  # $1 nom (sa sortie va dans $d/$1.txt), puis des variables d'environnement en plus.
  # `exec` : le pid du lancement en arrière-plan est celui du script.
  passage() {
    local nom=$1
    shift
    exec env FAUX_DOSSIER="$d" XCODEBUILD="$d/faux" XCRUN="$d/faux" MESURER=0 \
      DESTINATION='platform=iOS Simulator,id=X' RESULTATS="$d/r-$nom" GITHUB_STEP_SUMMARY="$d/resume-$nom.md" \
      PROJET="$d/projet" SOURCES_TESTS="$d/sources" GITHUB_ACTIONS= VERROU="$d/verrou" VERROU_PAS=0.1 VERROU_QUI="$nom" \
      VERROU_POSTE="$d/faux-verrou-poste.py" VERROU_POSTE_TENU=1 VEILLE_DU_POSTE=non "$@" \
      "$BASH" scripts/tests-simulateur.sh > "$d/$nom.txt" 2>&1
  }
  # Attendre qu'une commande réussisse, 10 s au plus.
  jusqua() {
    local n=0
    until "$@" 2>/dev/null; do
      n=$((n + 1))
      [ "$n" -lt 100 ] || return 1
      sleep 0.1
    done
  }
  # La sortie du passage $1, attendue 10 s au plus : au-delà il est arrêté, sortie 124 —
  # un verrou qui ne se rend plus ne fige pas l'autotest.
  fin() {
    if ! jusqua eval "! kill -0 $1"; then
      kill "$1"
      rm -f "$d/retenir"
      jusqua eval "! kill -0 $1" || kill -9 "$1"
      wait "$1" 2> /dev/null
      return 124
    fi
    wait "$1"
  }
  joues() { local n; n=$(grep -c '^test ' "$d/appels" 2>/dev/null); echo "${n:-0}"; }
  attendu() { [ "$2" = "$3" ] || { echo "❌ $1 : $2 (attendu $3)"; rate=$((rate + 1)); }; }
  local a b sa sb intrus
  echo "$vert" > "$d/resume.json"
  echo 0 > "$d/sortie-test"

  # Deux passages en même temps : le second attend, dit qui tient le verrou, puis joue (#108).
  rm -f "$d/appels"; touch "$d/retenir"
  passage A & a=$!
  jusqua grep -q '^test ' "$d/appels" || { echo "❌ le premier passage ne joue pas"; rate=$((rate + 1)); }
  attendu "le pid de la fiche du verrou" "$(cat "$d/verrou/pid" 2>/dev/null)" "$a"
  passage B & b=$!
  jusqua grep -q '⏳ simulateur pris par A (pid '"$a"') depuis 20' "$d/B.txt" \
    || { echo "❌ le second passage ne dit pas qui tient le verrou, ni depuis quand"; rate=$((rate + 1)); }
  sleep 0.5
  attendu "passages joués pendant que le premier tient le verrou" "$(joues)" 1
  rm -f "$d/retenir"
  fin "$a"; sa=$?
  fin "$b"; sb=$?
  attendu "sorties des deux passages" "$sa $sb" "0 0"
  attendu "passages joués, l'un après l'autre" "$(joues)" 2
  attendu "extinctions du simulateur démarré" "$(grep -c '^simctl shutdown X$' "$d/appels")" 2
  [ ! -e "$d/verrou" ] || { echo "❌ le verrou n'est pas rendu"; rate=$((rate + 1)); }

  # Un verrou sans fiche, tout frais : son preneur écrit sa fiche — il ne se reprend pas.
  # Sa fiche dit ensuite un processus mort : orphelin, il se reprend.
  rm -f "$d/appels"; mkdir "$d/verrou"
  passage C & a=$!
  jusqua grep -q '⏳' "$d/C.txt"; sleep 0.5
  attendu "passage joué sous un verrou frais sans fiche" "$(joues)" 0
  echo 99999999 > "$d/verrou/pid"
  fin "$a"
  attendu "sortie après la reprise d'un verrou orphelin" "$?" 0
  grep -q '🔓 verrou orphelin repris' "$d/C.txt" \
    || { echo "❌ la reprise du verrou orphelin ne se dit pas"; rate=$((rate + 1)); }
  attendu "passage joué après la reprise" "$(joues)" 1
  [ ! -e "$d/verrou" ] || { echo "❌ le verrou repris n'est pas rendu"; rate=$((rate + 1)); }

  # Un verrou sans fiche depuis plus d'une minute : son preneur est mort avant de l'écrire.
  mkdir "$d/verrou"; touch -t 202001010000 "$d/verrou"
  passage D & a=$!
  fin "$a"
  attendu "sortie après la reprise d'un vieux verrou sans fiche" "$?" 0

  # L'arrêt par le pid de la fiche : xcodebuild ne survit pas, simulateur éteint, verrou rendu.
  rm -f "$d/appels" "$d/pid-test"; touch "$d/retenir"
  passage E & a=$!
  jusqua grep -q '^test ' "$d/appels" && jusqua test -s "$d/pid-test"
  kill "$(cat "$d/verrou/pid")"
  fin "$a"
  attendu "sortie d'un passage arrêté par son pid" "$?" 143
  jusqua eval '! kill -0 "$(cat "$d/pid-test")"' \
    || { echo "❌ xcodebuild survit au passage arrêté"; rate=$((rate + 1)); }
  attendu "extinction du simulateur à l'arrêt" "$(grep -c '^simctl shutdown X$' "$d/appels")" 1
  [ ! -e "$d/verrou" ] || { echo "❌ le verrou n'est pas rendu à l'arrêt"; rate=$((rate + 1)); }
  rm -f "$d/retenir"

  # Le verrou d'un autre, vivant : en CI il ne coûte rien (pas de verrou), et il n'est pas touché.
  sleep 30 & intrus=$!
  rm -f "$d/appels"; mkdir "$d/verrou"; echo "$intrus" > "$d/verrou/pid"
  passage F GITHUB_ACTIONS=true & a=$!
  fin "$a"
  attendu "sortie en CI malgré le verrou d'un autre" "$?" 0
  attendu "fiche du verrou d'un autre après un passage de CI" "$(cat "$d/verrou/pid" 2>/dev/null)" "$intrus"
  { kill "$intrus"; wait "$intrus"; } 2>/dev/null

  # Le verrou tenu par un ancêtre (un lanceur l'a pris pour ce passage) : ni attendu, ni rendu.
  # Et un simulateur déjà démarré avant le passage ne s'éteint pas.
  rm -f "$d/appels"; echo $$ > "$d/verrou/pid"; touch "$d/deja-demarre"
  passage G & a=$!
  fin "$a"
  attendu "sortie sous le verrou d'un ancêtre" "$?" 0
  attendu "fiche du verrou d'un ancêtre après le passage" "$(cat "$d/verrou/pid" 2>/dev/null)" "$$"
  attendu "extinctions d'un simulateur déjà démarré" "$(grep -c '^simctl shutdown' "$d/appels")" 0

  # Le verrou COMMUN du poste (#255) : pris d'abord, avec un libellé, et il DEVIENT le
  # passage ; déjà tenu, il ne se reprend pas ; en CI, pas de verrou ; absent, le passage
  # joue et le dit. Le faux verrou s'inscrit aux appels, puis devient la commande.
  cat > "$d/faux-verrou-poste.py" <<'FAUX'
import os, sys
with open(os.path.join(os.environ["FAUX_DOSSIER"], "appels"), "a", encoding="utf-8") as f:
    f.write("verrou-poste " + " ".join(sys.argv[1:sys.argv.index("--")]) + "\n")
commande = sys.argv[sys.argv.index("--") + 1:]
os.execvp(commande[0], commande)
FAUX
  rm -f "$d/appels"
  passage I VERROU_POSTE_TENU= & a=$!
  fin "$a"
  attendu "sortie sous le verrou commun" "$?" 0
  attendu "verrou commun pris" "$(grep -c '^verrou-poste prendre --libelle xcodebuild test (CoproFirst-iOS)' "$d/appels")" 1
  attendu "Xcode prêt, puis le verrou commun (#658)" "$(head -2 "$d/appels" | cut -d' ' -f1 | xargs)" "-checkFirstLaunchStatus verrou-poste"
  attendu "passage joué sous le verrou commun" "$(joues)" 1
  rm -f "$d/appels"
  passage J & a=$!
  fin "$a"
  attendu "verrou commun repris alors qu'il est tenu" "$(grep -c '^verrou-poste' "$d/appels")" 0
  rm -f "$d/appels"
  passage K VERROU_POSTE_TENU= GITHUB_ACTIONS=true & a=$!
  fin "$a"
  attendu "verrou commun pris en CI" "$(grep -c '^verrou-poste' "$d/appels")" 0
  rm -f "$d/appels"
  passage L VERROU_POSTE_TENU= VERROU_POSTE="$d/absent.py" & a=$!
  fin "$a"
  attendu "sortie sans verrou commun" "$?" 0
  attendu "passage joué sans verrou commun" "$(joues)" 1
  grep -q 'sans verrou commun du poste' "$d/L.txt" \
    || { echo "❌ l'absence du verrou commun ne se dit pas"; rate=$((rate + 1)); }

  # Un verrou qui ne peut pas se poser (son répertoire n'existe pas) : INCONNU, sans attendre.
  rm -rf "$d/verrou" "$d/appels"
  passage H VERROU="$d/absent/verrou" & a=$!
  fin "$a"
  attendu "sortie quand le verrou ne peut pas se poser" "$?" 2
  attendu "passage joué sans verrou possible" "$(joues)" 0
  autotest_gestes
  rm -rf "${d:?}"
  [ "$rate" -eq 0 ] && echo "✅ tests-simulateur : autotest" && return 0
  return 1
}
