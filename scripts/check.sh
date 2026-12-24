#!/usr/bin/env bash
# Sanity checks, run locally and in CI:  scripts/check.sh
# - manifest.json is valid and has what Omarchy requires
# - every file the manifest points at exists, and the module id in code matches the manifest
# - translations: valid, no unknown keys, every key used in code (and every EQ preset) is in en.json
# - Model.js passes its unit tests (when node is installed)
# - scripts pass shellcheck and run against a fake sonyeq (no headset needed)
# - the QML files pass qmllint (syntax)
# - nothing that looks like a Bluetooth address or a secret is committed
set -euo pipefail
cd "$(dirname "$0")/.."

fail() { echo "check: $*" >&2; exit 1; }

command -v jq >/dev/null || fail "jq is required"

jq -e . manifest.json >/dev/null || fail "manifest.json is not valid JSON"
jq -e '.schemaVersion == 1' manifest.json >/dev/null || fail "schemaVersion must be 1"
for field in id name version kinds entryPoints; do
  jq -e --arg f "$field" 'has($f)' manifest.json >/dev/null || fail "manifest.json is missing '$field'"
done

id=$(jq -r .id manifest.json)
[[ $id =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || fail "invalid plugin id '$id'"
[[ $id != omarchy.* ]] || fail "plugin id must not use the reserved omarchy.* namespace"

while IFS= read -r entry; do
  [[ -f $entry ]] || fail "manifest entry point not found: $entry"
done < <(jq -r '.entryPoints | to_entries[] | .value' manifest.json)

for f in Panel.qml ConduitButton.qml ConduitSwitch.qml ConduitSlider.qml ConduitSegmented.qml ConduitEqColumns.qml ConduitBattery.qml ConduitDotNumeral.qml Glyphs.js Model.js scripts/sony.sh; do
  [[ -f $f ]] || fail "missing $f"
done

# Layout rules: popup width and the spacing scale.
scripts/layout-check.sh || fail "Panel.qml breaks the layout rules"

# The module id used in code must match the manifest id.
grep -q "moduleName: \"$id\"" Panel.qml || fail "Panel.qml moduleName does not match manifest id '$id'"

# Settings the code reads must be declared in the manifest (so they show up in Omarchy's settings).
while IFS= read -r key; do
  jq -e --arg k "$key" '.barWidget.schema | map(.key) | index($k) != null' manifest.json >/dev/null \
    || fail "Panel.qml reads setting '$key' but manifest.json does not declare it"
done < <(grep -o 'setting("[^"]*"' Panel.qml | sed -E 's/setting\("([^"]*)"/\1/' | sort -u)

# Translations: valid JSON, no unknown keys, and every key used in code exists in en.json.
for f in i18n/*.json; do jq -e 'type == "object"' "$f" >/dev/null || fail "$f is not a JSON object"; done
[[ -f i18n/en.json ]] || fail "i18n/en.json (the reference catalog) is missing"
for f in i18n/*.json; do
  extra=$(jq -r --slurpfile en i18n/en.json 'keys[] | select(. as $k | ($en[0] | has($k)) | not)' "$f")
  [[ -z $extra ]] || fail "$f has keys that are not in en.json: $extra"
done
while IFS= read -r key; do
  jq -e --arg k "$key" 'has($k)' i18n/en.json >/dev/null || fail "code uses strings.t(\"$key\") but en.json does not define it"
done < <(grep -o -h 'strings\.t("[^"]*")' ./*.qml | sed -E 's/.*strings\.t\("([^"]*)"\)/\1/' | sort -u)

# Every EQ preset is labelled through strings.t("preset." + name), which the grep above cannot see.
if command -v node >/dev/null; then
  while IFS= read -r preset; do
    jq -e --arg k "preset.$preset" 'has($k)' i18n/en.json >/dev/null || fail "no translation key 'preset.$preset' in en.json for the preset '$preset'"
  done < <(node -e '
    const src = require("fs").readFileSync("Model.js", "utf8").replace(/^\.pragma library\s*$/m, "");
    console.log(new Function(src + "\nreturn PRESETS;")().join("\n"));')
else
  echo "check: node not found, skipping the preset translation check"
fi

# Unit tests for Model.js (reading sonyeq output, quick toggle, low battery, command lines).
if command -v node >/dev/null; then
  node tests/model.test.js >/dev/null || fail "tests/model.test.js failed (run it to see why)"
else
  echo "check: node not found, skipping tests/model.test.js"
fi

# Shell scripts: shellcheck (when installed) and the tests that run them against a fake sonyeq.
if command -v shellcheck >/dev/null; then
  shellcheck scripts/*.sh tests/*.sh || fail "shellcheck found problems"
else
  echo "check: shellcheck not found, skipping it"
fi
if command -v node >/dev/null; then
  tests/scripts.test.sh >/dev/null || fail "tests/scripts.test.sh failed (run it to see why)"
else
  echo "check: node not found, skipping tests/scripts.test.sh"
fi

# QML: qmllint catches syntax errors. The Omarchy modules (qs.*) are not installed here, so it
# cannot check types or property names, only the shape of the code. CI sets REQUIRE_QMLLINT=1 so
# a missing qmllint fails there instead of being skipped.
qmllint_bin=""
for c in qmllint6 qmllint /usr/lib/qt6/bin/qmllint /usr/lib/x86_64-linux-gnu/qt6/bin/qmllint; do
  if command -v "$c" >/dev/null 2>&1; then qmllint_bin=$(command -v "$c"); break; fi
done
if [[ -n $qmllint_bin ]]; then
  # Canary: a file with a syntax error must make qmllint fail, or this check proves nothing.
  canary=$(mktemp --suffix=.qml)
  printf 'import QtQuick\nItem {\n  function f( {\n}\n' > "$canary"
  if timeout 60 "$qmllint_bin" "$canary" >/dev/null 2>&1; then rm -f "$canary"; fail "qmllint did not flag a syntax error in a known-bad file (this qmllint cannot be trusted)"; fi
  rm -f "$canary"
  if ! lint_out=$(timeout 120 "$qmllint_bin" ./*.qml 2>&1); then
    printf '%s\n' "$lint_out" | tail -25 >&2
    fail "qmllint reported a problem (run: qmllint ./*.qml)"
  fi
elif [[ ${REQUIRE_QMLLINT:-} == 1 ]]; then
  fail "qmllint is required but not installed"
else
  echo "check: qmllint not found, skipping it"
fi

# The files to scan: what git tracks or would track, or every file when this is not a git checkout.
list_files() {
  if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    git ls-files --cached --others --exclude-standard -z
  else
    find . -type f -not -path './.git/*' -print0
  fi
}

# Bluetooth addresses identify a person's device. Never commit one (tracked and untracked-but-not-ignored files).
mac='([0-9A-Fa-f]{2}[:-]){5}[0-9A-Fa-f]{2}'
if list_files | xargs -0 grep -I -n -E -e "$mac" -- 2>/dev/null \
    | grep -v -E '^scripts/check\.sh:'; then
  fail "found text that looks like a Bluetooth address (use a made-up one, or none)"
fi
secret='BEGIN (RSA |EC |OPENSSH |ENCRYPTED )?PRIVATE KEY|ghp_[A-Za-z0-9]{20,}|gho_[A-Za-z0-9]{20,}|xox[bp]-[A-Za-z0-9-]{10,}'
if list_files | xargs -0 grep -I -n -E -e "$secret" -- 2>/dev/null \
    | grep -v -E '^scripts/check\.sh:'; then
  fail "found text that looks like a credential"
fi

echo "check: ok ($id)"
