#!/usr/bin/env bash
# relay-decisions.sh — quelles décisions sont vraiment dans cette version ?
# Une décision prise et codée peut manquer dans ce qu'on met en ligne (branche de version, report oublié).
#
# Dans docs/context/DECISIONS.md, sous le titre d'une décision, une ligne :
#   État : décidée
#   État : codée `abc1234` `def5678`
#   État : en ligne `abc1234` (v1.4.0)
#   État : abandonnée
#
# Usage : ./docs/scripts/relay-decisions.sh [branche|étiquette|commit] [--strict]     (défaut : HEAD)
#   --strict : code 1 si un commit cité manque dans la version, ou si un état est illisible.
# Un commit est « dans la version » s'il en est un ancêtre, ou si un commit du même titre s'y trouve (report par cherry-pick).
# Limite : un commit présent ne prouve pas que la décision est bien appliquée, ni qu'elle est déployée. Cela se vérifie en marche.
set -euo pipefail

REF="HEAD"; STRICT=false
for a in "$@"; do
  case "$a" in
    --strict) STRICT=true ;;
    -h|--help) sed -n '2,16p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    -*) echo "[RELAY] option inconnue : $a" >&2; exit 2 ;;
    *) REF="$a" ;;
  esac
done

cd "$(git rev-parse --show-toplevel 2>/dev/null || echo .)"
F="${RELAY_DECISIONS_FILE:-docs/context/DECISIONS.md}"
[ -f "$F" ] || { echo "[RELAY] ℹ️  Pas de $F : rien à contrôler"; exit 0; }
git rev-parse -q --verify "$REF^{commit}" >/dev/null || { echo "[RELAY] ❌ version introuvable : $REF" >&2; exit 2; }

SUBJECTS=$(git log --format=%s "$REF")
IN=0; MISSING=0; TODO=0; BAD=0
while IFS=$'\t' read -r title state; do
  case "$state" in
    abandonnée*) continue ;;
    décidée*) TODO=$((TODO + 1)); echo "[RELAY] ℹ️  Décidée, pas codée : $title"; continue ;;
    codée*|"en ligne"*) ;;
    *) BAD=$((BAD + 1)); echo "[RELAY] ⚠️  État non reconnu « $state » : $title"; continue ;;
  esac
  hashes=$(grep -oE '`[0-9a-f]{7,40}`' <<<"$state" | tr -d '`' || true)
  if [ -z "$hashes" ]; then
    BAD=$((BAD + 1)); echo "[RELAY] ⚠️  Aucun commit cité : $title"; continue
  fi
  ok=true
  for h in $hashes; do
    if ! git rev-parse -q --verify "$h^{commit}" >/dev/null; then
      ok=false; echo "[RELAY] ❌ Commit $h inconnu dans ce dépôt : $title"
    elif ! git merge-base --is-ancestor "$h" "$REF" \
      && ! grep -qxF -- "$(git log -1 --format=%s "$h")" <<<"$SUBJECTS"; then
      ok=false; echo "[RELAY] ❌ ABSENTE de $REF (commit $h) : $title"
    fi
  done
  if $ok; then IN=$((IN + 1)); else MISSING=$((MISSING + 1)); fi
done < <(awk '
  /^```/ { code = !code }
  code { next }
  /^##+ / { t = $0; sub(/^#+ +/, "", t); next }
  /^[->* ]*État *: */ { s = $0; sub(/^[->* ]*État *: */, "", s); gsub(/\*/, "", s); printf "%s\t%s\n", substr(t, 1, 120), s }
' "$F")

echo "[RELAY] ── Décisions dans $REF : $IN présente(s), $MISSING absente(s), $TODO pas codée(s), $BAD à corriger ──"
if $STRICT && [ $((MISSING + BAD)) -gt 0 ]; then exit 1; fi
exit 0
