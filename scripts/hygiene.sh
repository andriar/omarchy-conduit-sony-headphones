#!/bin/bash
# hygiene.sh: block leaks before they reach a public repo. Run from the repo root (CI and locally).
# Checks the tracked files (and untracked ones that are not ignored):
#   1. secrets: private keys, cloud and token formats, JWTs, credentials inside URLs
#   2. e-mail addresses: only noreply and example addresses may appear
#   3. a private deny-list of names (HYGIENE_DENYLIST, a regex; kept in the repo's Actions variables so
#      the names themselves are not published). Empty = skipped with a notice (forks have no variables).
#   4. images only in the folders meant for them (a screenshot can leak what no text scan sees)
#   5. files that must never be committed (keys, profiles, .env)
# Exit 0 = clean, 1 = found something.
set -uo pipefail

fail=0
bad() { echo "hygiene: $*" >&2; fail=1; }
files() { git ls-files --cached --others --exclude-standard -z; }
scan() { # regex -> matching lines "file:line:text", never this script's own pattern lines
  files | xargs -0 grep -I -n -i -E -e "$1" -- 2>/dev/null | grep -v -E '^scripts/hygiene\.sh:' || true
}

# 1. secrets
secret_re='-----BEGIN [A-Z ]*PRIVATE KEY-----|AKIA[0-9A-Z]{16}|ASIA[0-9A-Z]{16}|gh[pousr]_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{20,}|xox[abprs]-[A-Za-z0-9-]{10,}|sk-[A-Za-z0-9_-]{20,}|AIza[0-9A-Za-z_-]{35}|eyJ[A-Za-z0-9_-]{10,}\.eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}|[a-z][a-z0-9+.-]*://[^/[:space:]:@]+:[^/[:space:]@]{3,}@[A-Za-z0-9.-]+'
hits=$(scan "$secret_re")
[[ -z $hits ]] || { bad "possible secret:"; echo "$hits" | cut -c1-140 >&2; }

# 2. e-mail addresses
email_re='[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,}'
hits=$(scan "$email_re" | grep -v -i -E '@(users\.noreply\.github\.com|noreply\.github\.com|anthropic\.com|example\.(com|org|net)|[a-z0-9.-]*\.example|localhost)\b|\bt@t\b' | grep -v -E '\.(svg|tpl|js):.*@(media|keyframes|font-face|import|charset)' || true)
# QML/JS decorators and `a@b` inside code are not addresses; keep only lines that really look like mail
hits=$(echo "$hits" | grep -E '[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+\.[A-Za-z]{2,}' | grep -v -E 'git@github\.com' || true)
[[ -z $hits ]] || { bad "e-mail address (only noreply/example addresses may be published):"; echo "$hits" | cut -c1-140 >&2; }

# 3. private deny-list
if [[ -n ${HYGIENE_DENYLIST:-} ]]; then
  hits=$(scan "$HYGIENE_DENYLIST")
  [[ -z $hits ]] || { bad "a name from the private deny-list appears in the files:"; echo "$hits" | cut -c1-140 >&2; }
else
  echo "hygiene: notice: HYGIENE_DENYLIST is empty, name check skipped (normal for pull requests from forks)"
fi

# 4. images only where expected
while IFS= read -r -d '' f; do
  case $f in docs/*|design/*|theme/backgrounds/*|*/docs/*|preview.png|preview.jpg|preview.webp) ;; *) bad "image outside docs/, design/, theme/backgrounds/ or a root preview.png: $f" ;; esac
done < <(files | grep -z -i -E '\.(png|jpe?g|gif|webp|bmp|tiff?|pdf)$' || true)

# 5. files that must not be committed
hits=$(files | tr '\0' '\n' | grep -E '(^|/)(\.env(\..*)?|id_(rsa|ed25519|ecdsa)|.*\.(pem|key|p12|pfx|ovpn|kdbx))$' || true)
[[ -z $hits ]] || { bad "a key, profile or env file is tracked:"; echo "$hits" >&2; }

(( fail )) && exit 1
echo "hygiene: ok"
