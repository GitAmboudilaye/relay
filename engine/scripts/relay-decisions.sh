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
# Un commit est « dans la version » s'il en est un ancêtre, ou si un commit du même titre s'y trouve (report par cherry-pick) :
# ce second cas est toujours affiché, à vérifier. Un commit annulé ensuite par git revert compte comme absent.
# Limite : un commit présent ne prouve pas que la décision est bien appliquée, ni qu'elle est déployée. Cela se vérifie en marche.
set -euo pipefail

REF="HEAD"; STRICT=false
for a in "$@"; do
  case "$a" in
    --strict) STRICT=true ;;
    -h|--help) sed -n '2,18p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    -*) echo "[RELAY] option inconnue : $a" >&2; exit 2 ;;
    *) REF="$a" ;;
  esac
done

cd "$(git rev-parse --show-toplevel 2>/dev/null || echo .)"
F="${RELAY_DECISIONS_FILE:-docs/context/DECISIONS.md}"
[ -f "$F" ] || { echo "[RELAY] ℹ️  Pas de $F : rien à contrôler"; exit 0; }
git rev-parse -q --verify "$REF^{commit}" >/dev/null || { echo "[RELAY] ❌ version introuvable : $REF" >&2; exit 2; }

# Du plus récent au plus ancien : « hash<TAB>titre ».
LOG=$(git log --topo-order --format='%h%x09%s' "$REF")

# Le commit $1 est-il annulé dans la version, d'après « This reverts commit … » ? Un revert annulé lui-même ne compte plus.
reverted() {
  local full r
  full=$(git rev-parse "$1")
  for r in $(git log --topo-order --format=%h --fixed-strings --grep="This reverts commit $full" "$REF"); do
    if ! reverted "$r"; then echo "$r"; return 0; fi
  done
  return 1
}
# Même question d'après les titres : utile quand l'annulation a été reportée d'une autre branche (hash différent).
reverted_by_title() {
  local last
  last=$(T="$1" awk -F'\t' '
    { s = $0; sub(/^[^\t]*\t/, "", s); t = ENVIRON["T"] }
    s == t || s == "Reapply \"" t "\"" || s == "Revert \"Revert \"" t "\"\"" { exit }
    s == "Revert \"" t "\"" { print $1; exit }' <<<"$LOG")
  [ -n "$last" ] && ! reverted "$last" >/dev/null && echo "$last"
}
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
    else
      subject=$(git log -1 --format=%s "$h"); c="$h"
      if ! git merge-base --is-ancestor "$h" "$REF"; then
        c=$(T="$subject" awk -F'\t' '{ s = $0; sub(/^[^\t]*\t/, "", s) } s == ENVIRON["T"] { print $1; exit }' <<<"$LOG")
        if [ -z "$c" ]; then ok=false; echo "[RELAY] ❌ ABSENTE de $REF (commit $h) : $title"; continue; fi
      fi
      if r=$(reverted "$c") || r=$(reverted_by_title "$subject"); then
        ok=false; echo "[RELAY] ❌ ANNULÉE ? à vérifier (revert $r dans $REF) : $title"
      elif [ "$c" != "$h" ]; then
        echo "[RELAY] ⚠️  Présente par un commit du même titre ($c pour $h), à vérifier : $title"
      fi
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
