#!/usr/bin/env bash
# essais.sh — pour chaque contrôle : un cas FAUTIF qui doit bloquer ou avertir, un cas BON qui doit passer.
# Né de la v1.26.0 : un bouclier bloquant était éteint depuis des semaines sans que rien ne le dise.
# Usage : tests/essais.sh [racine-du-moteur]   (défaut : ce dépôt). Dossiers temporaires, aucun réseau.
set -uo pipefail
R="$(cd "${1:-$(dirname "$0")/..}" && pwd)"
T=$(mktemp -d "${TMPDIR:-/tmp}/relay-essais-XXXXXX") || exit 1
trap 'rm -rf -- "$T"' EXIT
OK=0; KO=0
bon()  { OK=$((OK+1)); echo "bon   $1"; }
rate() { KO=$((KO+1)); echo "RATE  $1"; [ -n "${2:-}" ] && printf '%s\n' "$2" | tail -5; }
# attend <nom> <code attendu> <motif présent | !motif absent> <commande…>
attend() {
  local nom="$1" code="$2" motif="$3" out k; shift 3
  out=$("$@" 2>&1); k=$?
  if [ "$k" != "$code" ]; then rate "$nom (code $k, attendu $code)" "$out"; return; fi
  case "$motif" in
    "") bon "$nom" ;;
    !*) if grep -qF -- "${motif#!}" <<<"$out"; then rate "$nom (présent à tort : ${motif#!})" "$out"; else bon "$nom"; fi ;;
    *)  if grep -qF -- "$motif" <<<"$out"; then bon "$nom"; else rate "$nom (absent : $motif)" "$out"; fi ;;
  esac
}
NUM=0
projet() {  # projet neuf, déjà committé, sur une branche de travail
  NUM=$((NUM+1)); P="$T/p$NUM"; mkdir "$P"; cd "$P" || exit 1
  git init -q; git config user.email essai@relay.test; git config user.name Essai; git config commit.gpgsign false
  "$R/bin/relay-init.sh" --project-name Essai --stack "X" --lang "JS" --domain "todo" --actors "user" --llm generic >/dev/null 2>&1
  git add -A; git commit -q --no-verify -m init; git checkout -q -b travail
}
C=./docs/scripts/relay-check.sh
commits() { local i; for i in $(seq "$1"); do git commit -q --no-verify --allow-empty -m "c$i"; done; }
lignes() { awk -v n="$1" 'BEGIN { for (i = 0; i < n; i++) print "> historique" }' >> NEXT_SESSION.md; }

echo "── Taille et fraîcheur de la reprise"
projet; attend "reprise courte : pas d'alerte" 0 "!trop lourde" $C --strict
awk 'BEGIN { for (i = 0; i < 45000; i++) printf "x"; print "" }' >> NEXT_SESSION.md
attend "une ligne géante : avertit" 0 "Reprise trop lourde" $C --strict
attend "une ligne géante : plus de « Sain »" 0 "!🟢 Sain" $C --score-only
projet; lignes 250; attend "trop de lignes : avertit sans bloquer" 0 "Reprise trop lourde" $C --strict
projet; commits 30; attend "30 commits : pas périmée" 0 "!périmée" $C
commits 1; attend "31 commits : périmée" 0 "Reprise périmée" $C
git checkout -q -b version HEAD~5; git checkout -q -b autre; commits 31; git checkout -q version; git merge -q --no-ff --no-verify -m fusion autre
attend "branche de version ancienne : avertit, ne bloque pas" 0 "Reprise périmée" $C --strict
echo "> repris" >> NEXT_SESSION.md; attend "reprise en cours d'écriture : pas périmée" 0 "!périmée" $C

echo "── Alerte P0/P1"
ki() { printf '# KNOWN_ISSUES\n\n## Findings P1 (élevé)\n### KI-001 — défaut (%s)\n' "$1" > docs/rules/KNOWN_ISSUES.md; }
projet
ki "ouvert";                  attend "défaut ouvert : signalé" 0 "1 P0/P1 ouvert" $C --score-only
ki "🟡 partiel, ✅ CORRIGÉ en partie"; attend "défaut partiel : signalé" 0 "1 P0/P1 ouvert" $C --score-only
ki "non corrigé";             attend "« corrigé » sans ✅ : signalé" 0 "1 P0/P1 ouvert" $C --score-only
for m in RÉSOLU CORRIGÉ FERMÉ CLOS; do ki "✅ $m v2"; attend "défaut ✅ $m : pas signalé" 0 "!P0/P1 ouvert" $C --score-only; done

echo "── Clôture"
projet
rm docs/context/SESSIONS_LOG.md; printf '# Journal\n' > docs/context/SESSIONS_LOG.md; git add -A
GIT_COMMITTER_DATE="2020-01-01T00:00:00" git commit -q --amend --no-verify --date "2020-01-01T00:00:00" -m vieux
attend "ouverture, rien fait aujourd'hui : silence" 0 "!avant de clôturer" $C
commits 1; attend "travail du jour sans journal : avertit" 0 "avant de clôturer" $C
printf '## %s — séance\n' "$(date +%Y-%m-%d)" >> docs/context/SESSIONS_LOG.md; attend "journal écrit : silence" 0 "!avant de clôturer" $C

echo "── Ce qui bloque bloque toujours"
projet; printf 'const k = "AKIA%s";\n' IOSFODNN7EXAMPLE > a.js; git add a.js; attend "secret : bloque" 1 "AWS" $C --strict
for w in 'api_key = "abcdefgh12345"' 'apiKey = "abcdefgh12345"' 'Password = "abcdefgh12345"' '"ClientSecret": "abcdefgh12345"'; do
  printf '%s\n' "$w" > a.js; git add a.js; attend "« $w » : avertit" 0 "secret potentiel en clair" $C --strict; done
printf 'const apiKey = process.env.API_KEY;\n' > a.js; git add a.js; attend "clé lue dans l'environnement : silence" 0 "!secret potentiel en clair" $C --strict
projet; printf 'const k = 1;\n' > a.js; git add a.js; attend "code propre : passe" 0 "" $C --strict
printf '\n[forbidden_patterns]\ninterdit\\( | msg=appel proscrit | exclude-path=ancien/\n' >> docs/.relay/rules.conf
printf 'interdit();\n' > b.js; git add b.js; attend "motif interdit : bloque" 1 "appel proscrit" $C --strict
git rm -q -f --cached b.js; rm b.js; mkdir ancien; printf 'interdit();\n' > ancien/b.js; git add ancien; attend "motif interdit, chemin exclu : passe" 0 "" $C --strict
git add docs/.relay/rules.conf; attend "rules.conf modifié : ne se bloque pas lui-même" 0 "" $C --strict
projet; printf '\nTASK[X] status=pending effort=S depends=[] owner=session [verified-build]\n> Le superviseur approuve.\n> # ESCALADE_METIER: qui approuve ?\n' >> NEXT_SESSION.md
attend "escalade sans réponse : bloque" 1 "REPONSE_HUMAINE" $C --strict
sed -i 's/^> # ESCALADE_METIER.*/&\n> # REPONSE_HUMAINE: le gérant\n> ANCRAGE: acteur=gérant/' NEXT_SESSION.md; attend "escalade avec réponse : passe" 0 "" $C --strict
projet; git checkout -q master 2>/dev/null || git checkout -q main
attend "branche protégée : bloque" 1 "" ./docs/scripts/relay-branch-guard.sh
git checkout -q travail; attend "branche de travail : passe" 0 "" ./docs/scripts/relay-branch-guard.sh

echo "── Surface sensible"
projet; printf 'f(CancellationToken ct);\n' > a.cs; git add a.cs; attend "CancellationToken : silence" 0 "!Surface sensible touchée" $C
for w in "var sessionToken = 1" "string AuthenticationToken" "token = x" "f(CancellationToken ct, string accessToken)" "password = y" "apiKey = z"; do
  printf '%s;\n' "$w" > a.cs; git add a.cs; attend "« $w » : avertit" 0 "Surface sensible touchée" $C; done

echo "── Crochet pre-commit, sans clavier"
projet; printf 'let a = 1;\n' > a.js; git add a.js
attend "code propre : commit accepté" 0 "" setsid -w git commit -q -m propre
printf '\nTASK[Y] status=pending effort=S depends=[] owner=session [verified-run:abc1234]\n' >> NEXT_SESSION.md; printf 'let a = 2;\n' > a.js; git add a.js
attend "reprise invalide : refusé, avec la raison" 1 "Commit refusé" setsid -w git commit -q -m mauvais
[ "$(git log -1 --format=%s)" = propre ] && bon "le commit refusé n'existe pas" || rate "le commit refusé existe"

echo "── Audit d'alignement dans le résumé"
audit() { printf '# Journal\n\n## 2026-01-01 — Session #%s : x\n' "$1" > docs/context/SESSIONS_LOG.md; printf '> dernier audit d'"'"'alignement : #%s\n' "$2" > docs/context/STATE.md; }
B=./docs/scripts/relay-brief.sh; projet
attend "sans numéro : silence" 0 "!Audit d'alignement" $B
audit 17 10; attend "7 séances : silence" 0 "!Audit d'alignement" $B
audit 18 10; attend "8 séances : dû" 0 "Audit d'alignement : DÛ" $B
attend "rythme réglable" 0 "!Audit d'alignement" env RELAY_AUDIT_EVERY=20 $B

echo "── Décisions présentes dans une version"
projet; D=./docs/scripts/relay-decisions.sh
attend "aucun état noté : silence" 0 "0 présente(s), 0 absente(s), 0 pas codée(s), 0 à corriger" $D --strict
git branch livraison; git commit -q --no-verify --allow-empty -m "feat: retirer la page"; h=$(git rev-parse --short HEAD)
printf '\n## DEC-001 — Retirer la page\nÉtat : codée `%s`\n' "$h" >> docs/context/DECISIONS.md
attend "codée ici : présente" 0 "1 présente(s), 0 absente(s)" $D --strict
attend "absente de la version : bloque en --strict" 1 "ABSENTE de livraison" $D livraison --strict
attend "absente de la version : avertit sans --strict" 0 "ABSENTE de livraison" $D livraison
git stash -q; git checkout -q livraison; git commit -q --no-verify --allow-empty -m autre; git commit -q --no-verify --allow-empty -m "feat: retirer la page"; git checkout -q travail; git stash pop -q
attend "reportée par cherry-pick : présente" 0 "1 présente(s), 0 absente(s)" $D livraison --strict
attend "présente par le titre seulement : dit" 0 "Présente par un commit du même titre" $D livraison --strict
printf 'x\n' > page.txt; git add page.txt; git commit -q --no-verify -m "feat: page deux"; h=$(git rev-parse --short HEAD)
sed -i "s/^État : codée .*/État : codée \`$h\`/" docs/context/DECISIONS.md
attend "avant l'annulation : présente" 0 "1 présente(s), 0 absente(s)" $D --strict
cp docs/context/DECISIONS.md "$T/dec"; git stash -q; git revert --no-edit HEAD >/dev/null; cp "$T/dec" docs/context/DECISIONS.md
attend "annulée par git revert : bloque en --strict" 1 "ANNULÉE ? à vérifier" $D --strict
git checkout -q docs/context/DECISIONS.md; git commit -q --no-verify --amend -m "on retire la page deux" -m "This reverts commit $(git rev-parse "$h")."; cp "$T/dec" docs/context/DECISIONS.md
attend "annulée sous un autre titre : bloque en --strict" 1 "ANNULÉE ? à vérifier" $D --strict
git checkout -q docs/context/DECISIONS.md; git revert --no-edit HEAD >/dev/null; cp "$T/dec" docs/context/DECISIONS.md
attend "annulation annulée : présente" 0 "1 présente(s), 0 absente(s)" $D --strict
git checkout -q docs/context/DECISIONS.md; git checkout -q -b report livraison
git commit -q --no-verify --allow-empty -m "feat: page deux"; git commit -q --no-verify --allow-empty -m 'Revert "feat: page deux"'; cp "$T/dec" docs/context/DECISIONS.md
attend "report puis annulation reportée : bloque en --strict" 1 "ANNULÉE ? à vérifier" $D --strict
git checkout -q docs/context/DECISIONS.md; git commit -q --no-verify --allow-empty -m 'Reapply "feat: page deux"'; cp "$T/dec" docs/context/DECISIONS.md
attend "report remis ensuite : présente" 0 "1 présente(s), 0 absente(s)" $D --strict
printf '\n## DEC-002 — Plus tard\nÉtat : décidée\n' >> docs/context/DECISIONS.md; attend "décidée, pas codée : dit, ne bloque pas" 0 "pas codée : DEC-002" $D --strict
printf '\n## DEC-003 — Vague\nÉtat : codée\n' >> docs/context/DECISIONS.md; attend "codée sans commit : bloque en --strict" 1 "Aucun commit cité" $D --strict

echo "── Mise à jour d'un projet existant"
projet; sed -i '1s/.*/1.20.0/' docs/.relay-version
attend "crochet et motifs à jour : silence" 0 "!⚠️  ancien" env RELAY_CANONICAL="$R" ./docs/scripts/relay-update.sh --yes
printf '#!/usr/bin/env bash\n# perso\nread -r answer </dev/tty\n' > .git/hooks/pre-commit; cp .git/hooks/pre-commit "$T/hook"; sed -i '1s/.*/1.20.0/' docs/.relay-version
attend "ancien crochet : signalé" 0 "ancien crochet" env RELAY_CANONICAL="$R" ./docs/scripts/relay-update.sh --yes
cmp -s .git/hooks/pre-commit "$T/hook" && bon "ancien crochet jamais réécrit" || rate "ancien crochet réécrit"
sed -i '/msg=secret potentiel en clair/d' docs/.relay/rules.conf; printf '(api[_-]?key|secret|token|passwd)x | msg=vieux\n' >> docs/.relay/rules.conf; sed -i '1s/.*/1.20.0/' docs/.relay-version
attend "ancien motif « secrets » : signalé" 0 "ancien motif" env RELAY_CANONICAL="$R" ./docs/scripts/relay-update.sh --yes
projet; cp NEXT_SESSION.md "$T/ns"; printf '# à moi\n' >> docs/.relay/rules.conf; echo ':' > docs/scripts/perso.sh; chmod 644 docs/scripts/perso.sh; cp docs/.relay/rules.conf "$T/rc"
sed -i '1s/.*/1.20.0/' docs/.relay-version; attend "relay-update : passe" 0 "" env RELAY_CANONICAL="$R" ./docs/scripts/relay-update.sh --yes
if cmp -s NEXT_SESSION.md "$T/ns" && grep -q '# à moi' docs/.relay/rules.conf && [ ! -x docs/scripts/perso.sh ]; then bon "fichiers du projet intacts"; else rate "fichier du projet modifié"; fi
[ "$(head -1 docs/.relay-version)" = "$(cat "$R/VERSION")" ] && bon "version mise à jour" || rate "version non mise à jour"

echo; echo "$((OK+KO)) essais, $KO raté(s)"; [ "$KO" = 0 ]
