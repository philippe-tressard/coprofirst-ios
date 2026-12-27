#!/bin/bash
# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
#
# installer-outillage-ci.sh — XcodeGen et SwiftLint pour la CI, aux versions
# d'outillage.env, empreinte SHA-256 vérifiée avant tout usage ; puis le Xcode du runner
# comparé à `XCODE_CI` (#359) : un autre est dit, pas refusé. Homebrew n'épingle
# pas une version : sur le runner, il installerait la dernière, et la CI jugerait
# avec un autre outil que le poste.
#
# Les empreintes sont celles que GitHub publie pour chaque fichier de la release
# (champ `digest` de l'API) ; une montée de version les change dans ce fichier.
set -euo pipefail
cd "$(dirname "$0")/.."
source outillage.env

XCODEGEN_SHA256=4d9e34b62172d645eed6457cac13fc222569974098ef4ee9c3368bedf0196806
SWIFTLINT_SHA256=c1e429b0599cf1b516f369a2d9ec04eaf0e436f3c12b637df8851fa52ff694d0

# Un téléchargement en échec se rejoue, quelle que soit l'erreur : `--retry` seul ne rejoue que ce
# que curl juge transitoire, et le 30/11/2026 un « 618 » de l'hébergeur des releases a tué un lot
# d'interface en 0,4 s, avant tout test (#485). Au plus ESSAIS nouveaux essais, ATTENTE secondes
# entre deux (0 : l'attente croissante de curl, 1 s puis le double).
ESSAIS=4
ATTENTE=10

telecharger() { # url empreinte destination
  # Un hébergeur en panne fait tomber tous les jobs : une seule cause pour l'alerte (#841).
  curl -fsSL --retry "$ESSAIS" --retry-all-errors --retry-delay "$ATTENTE" -o "$3" "$1" \
    || { python3 -I scripts/causes_ci.py noter panne; exit 1; }
  echo "$2  $3" | shasum -a 256 -c - >/dev/null \
    || { echo "❌ empreinte inattendue : $1" >&2; exit 1; }
}

# `--autotest` : le VRAI curl contre un serveur local qui répond 618 avant de servir (#485). Un
# refus se rejoue ; un refus qui dure et une empreinte fausse restent des échecs. Serveur
# impossible à lancer : INCONNU, sortie 2.
autotest() {
  local port="" i bon
  unset RUNNER_TEMP  # ses refus sont voulus : rien ne se note
  d=$(mktemp -d)  # globale : le nettoyage de sortie la lit après le retour de la fonction
  printf outil > "$d/corps"
  bon=$(shasum -a 256 "$d/corps" | cut -d' ' -f1)
  python3 -I - "$d" <<'SERVEUR' &
import http.server
import pathlib
import sys

DOSSIER = pathlib.Path(sys.argv[1])
VUS: dict[str, int] = {}


class Refus(http.server.BaseHTTPRequestHandler):
    def do_GET(self):  # /N : N réponses 618, puis le fichier
        VUS[self.path] = VUS.get(self.path, 0) + 1
        corps = b"" if VUS[self.path] <= int(self.path.rsplit("/", 1)[-1]) else (DOSSIER / "corps").read_bytes()
        self.send_response(200 if corps else 618)
        self.send_header("Content-Length", str(len(corps)))
        self.end_headers()
        self.wfile.write(corps)

    def log_message(self, *_):
        pass


serveur = http.server.HTTPServer(("127.0.0.1", 0), Refus)
(DOSSIER / "port").write_text(str(serveur.server_address[1]))
serveur.serve_forever()
SERVEUR
  serveur=$!
  trap 'kill "$serveur" 2>/dev/null; rm -rf "$d"' EXIT
  for i in $(seq 50); do port=$(cat "$d/port" 2>/dev/null) && [ -n "$port" ] && break; sleep 0.1; done
  [ -n "$port" ] || { echo "❓ INCONNU : serveur local impossible à lancer, autotest non joué" >&2; return 2; }
  ATTENTE=0
  ( telecharger "http://127.0.0.1:$port/a/1" "$bon" "$d/recu" ) 2>/dev/null && [ "$(cat "$d/recu")" = outil ] \
    || { echo "❌ un refus HTTP (618) n'est pas rejoué" >&2; return 1; }
  ESSAIS=0
  ! ( telecharger "http://127.0.0.1:$port/b/9" "$bon" "$d/refuse" ) 2>/dev/null \
    || { echo "❌ un refus qui dure passe pour un succès" >&2; return 1; }
  ! ( telecharger "http://127.0.0.1:$port/c/0" "${bon/[0-9a-f]/x}" "$d/faux" ) 2>/dev/null \
    || { echo "❌ une empreinte fausse est acceptée" >&2; return 1; }
  echo "✅ autotest du téléchargement de l'outillage"
}
if [ "${1:-}" = --autotest ]; then autotest; exit $?; fi

OUTILS=${OUTILS_CI:-$HOME/outils-ci}
mkdir -p "$OUTILS/bin"
TRAVAIL=$(mktemp -d)
trap 'rm -rf "$TRAVAIL"' EXIT

telecharger "https://github.com/yonaskolb/XcodeGen/releases/download/$XCODEGEN_VERSION/xcodegen.zip" \
  "$XCODEGEN_SHA256" "$TRAVAIL/xcodegen.zip"
unzip -q "$TRAVAIL/xcodegen.zip" -d "$OUTILS"

telecharger "https://github.com/realm/SwiftLint/releases/download/$SWIFTLINT_VERSION/portable_swiftlint.zip" \
  "$SWIFTLINT_SHA256" "$TRAVAIL/swiftlint.zip"
unzip -q "$TRAVAIL/swiftlint.zip" -d "$OUTILS/swiftlint"
ln -sf "$OUTILS/swiftlint/swiftlint" "$OUTILS/bin/swiftlint"

# XcodeGen cherche ses préréglages (share/xcodegen/SettingPresets) à côté de son
# exécutable : appelé par un lien, il ne les trouve pas et génère des cibles de
# test SANS nom de produit (« Multiple commands produce …/.xctest »). Son dossier
# va donc tel quel dans le PATH, sans lien.
if [ -n "${GITHUB_PATH:-}" ]; then
  echo "$OUTILS/bin" >> "$GITHUB_PATH"
  echo "$OUTILS/xcodegen/bin" >> "$GITHUB_PATH"
fi
"$OUTILS/xcodegen/bin/xcodegen" --version
"$OUTILS/bin/swiftlint" version
XCODE_LU=$(xcodebuild -version 2>/dev/null | sed -n 's/^Xcode //p' | head -1)
if [ "$XCODE_LU" != "$XCODE_CI" ]; then
  echo "::warning::Xcode ${XCODE_LU:-illisible} sur le runner, ${XCODE_CI} dans outillage.env — à relever (XCODE_CI)"
fi
