# RELAY_PROTOCOL.md — [LLM-AGNOSTIC]
# Source canonique du protocole de relais. Le fichier d'instructions LLM (CLAUDE.md/SYSTEM.md/…) §7 en est le résumé.
# [ENGINE] Portable — se propage via relay-update.sh. §8 « Spécificités projet » = à remplir localement.

> Ce fichier est la référence ; en cas de divergence, il prime sur le résumé du fichier d'instructions LLM.

---

## 0. But du protocole

Permettre à des sessions LLM successives, **sans mémoire partagée**, de travailler sur le même projet
brownfield comme une équipe stable : reprendre l'état réel, ne rien casser, ne pas réinventer, et laisser
le projet dans un état où la session suivante repart en < 10 min.

Le support unique de passation est **`NEXT_SESSION.md`** : au plus 200 lignes **et 40 Ko**, viser 130 lignes et 16 Ko.
Une limite en lignes seule se contourne avec des lignes géantes. Tout le reste est consulté **à la demande**.

**Un fait, un seul endroit** (les autres fichiers y renvoient) :
| Fait | Fichier |
|---|---|
| Ce qu'il faut faire ensuite, et ce qui bloque | `NEXT_SESSION.md` |
| L'état actuel du projet | `STATE.md` |
| Ce qui s'est passé, séance par séance | `SESSIONS_LOG.md` |
| Une décision, sa raison et son état (décidée, codée, en ligne) | `DECISIONS.md` |
| Un défaut ouvert ou corrigé | `KNOWN_ISSUES.md` |

> **Ce que RELAY ne fait pas** : compenser ce qu'un modèle récent fait déjà (relire le code, tenir un plan). Pour juger une
> règle, demander : « que ferait le modèle actuel sans elle ? » Restent utiles : la reprise, les décisions, l'ancrage, les
> preuves et les gardes automatiques.

---

## 1. MRS — Memory Reconciliation Step (à l'ouverture)

Le projet est brownfield non audité : ce qu'une session précédente a écrit peut avoir vieilli.

Une seule règle compte : **ne jamais planifier sur un fait non vérifié.** Avant de retenir une tâche, chercher dans le code
si elle est déjà faite et si ce qu'elle suppose est vrai.

| Étiquette | Signification |
|---|---|
| `[verified-run]` (ou `[verified]`) | vu en marche, ou test exécuté |
| `[verified-build]` | lu ou compilé, **pas** exécuté |
| `[assumed]` | repris d'une autre séance, à vérifier avant usage |
| `[external]` | état hors du dépôt (base, serveur, magasin d'applications) : le mesurer, ou dire qu'on ne sait pas |

- « Compilé » n'est pas « prouvé ». Un correctif de sécurité n'est prouvé que si l'attaque a été jouée et refusée ;
  `relay-check.sh` signale un correctif resté en `[verified-build]`.
- Dire aussi **ce qui n'a pas été vérifié**.
- `[stale?]` reste accepté : c'est un `[assumed]` ancien, posé par `stale-detector.sh`.

> **Règle « MRS d'import »** : à l'amorçage depuis un projet jumeau (RELAY copié depuis un autre repo),
> tout fait hérité du jumeau est `[assumed-cross-project]` et doit être re-vérifié sur CE code avant usage.
> Une hypothèse vraie sur le projet source peut être fausse sur le nouveau.

---

## 2. Règle des 70 %

**But : une séance finie vaut mieux qu'une longue séance sans clôture.** On garde de quoi tester, écrire la reprise et pousser.

1. Lire `NEXT_SESSION.md`, vérifier (§1), ancrer les tâches métier (§4).
2. Retenir ce qui tiendra **avec ses essais et sa clôture** ; reporter le reste. Repère : S = 0,5 · M = 1 · L = 2, environ 3 points.
   `relay-check.sh` §10 additionne et avertit, il ne bloque pas (`RELAY_SCOPE_BUDGET` pour changer le repère).
3. Exposer le plan et attendre l'accord. Si l'humain a délégué (« fais au mieux », « je dors »), avancer dans ce qu'il a permis et
   **s'arrêter devant ce qu'il s'est réservé** : mise en ligne, vraies données, publication, dépense, suppression.
4. Mettre `NEXT_SESSION.md` à jour **après chaque tâche finie** : une séance peut être coupée à tout moment.
5. Clôturer dès que les tâches retenues sont finies, sans piocher dans la suite « parce qu'il reste du temps ».

---

## 3. Format des tâches

```
TASK[ID] status=pending|done effort=S|M|L depends=[ID,...] owner=session|user|external [verified|assumed|stale?|external]
> Description technique.
> ANCRAGE: acteur=... conforme=[§ref ou "non documenté"] permissions=... cas_limite=...   ← si logique métier
> # ESCALADE_METIER: [question métier précise]   ← si règle absente/ambiguë
> # REPONSE_HUMAINE: [réponse 1 ligne]            ← obligatoire si ESCALADE_METIER présent
```

- `done` → barrer la ligne `~~TASK[...]~~` et y inscrire le hash de commit (vérifié par `relay-check.sh`).
- `depends=[X]` non vide → tâche bloquée, l'ancrage peut attendre le déblocage.

---

## 4. Ancrage métier (Pilier — anti-robot)

Avant toute implémentation à logique métier, écrire dans le `TASK[]` :
1. **Acteur réel** — qui déclenche, a-t-il accès dans son workflow ?
2. **Réalité terrain** — concept réel du domaine ? conforme aux docs métier ?
3. **Cas limites** — données manquantes, concurrence, **accès cross-tenant / IDOR** si multi-tenant.
4. **Matrice permissions** si endpoint multi-acteurs.

`relay-check.sh` **bloque** le commit si une tâche `owner=session` débloquée contient des mots-clés
métier sans bloc `ANCRAGE:`.

### 4b. Ancrage sécu SÉLECTIF (rôle cybersécurité — Couches 2 & 4)

Le LLM est la couche faible : on ne lui demande **pas** de juger sa propre sécurité en permanence (excès
de confiance + inflation de tokens). À la place, un **grep déterministe** (`[security_surface]` de
`rules.conf`) détecte quand le diff touche une **surface sensible** (authN, authZ/IDOR, secrets, crypto,
SQL, upload, désérialisation). `relay-check.sh` (§9b) émet alors **un avertissement signal-only** invitant
à charger la checklist **`docs/rules/SECURITY_RULES.md`** et à écrire `SECURITY_ANCHOR:` dans le `TASK[]`.

- **Sélectif = token-négatif** : la checklist n'est chargée **que** si la surface est touchée — jamais en
  permanence. Le grep fait gratuitement le tri que le LLM ferait en lisant.
- **WARNING, pas bloquant** : la détection de surface est heuristique (faux positifs) → elle guide, ne gate
  pas. Le verdict reste humain. *(Le gate dur, lui, est la Couche 1 `[security_forbidden]` — secrets évidents.)*
- **Lucidité** : gate commit/CI, **pas** un IDS/WAF runtime ; ne remplace pas un pentest.
- **Couche 4 — auto-feed (mémoire des patterns)** : après avoir corrigé une faille (un finding sécu de
  `KNOWN_ISSUES.md` passé `✅ RÉSOLU`), enregistre **un pattern concret appris** dans la section
  `Patterns appris` de `SECURITY_RULES.md`, pour que la session suivante ne le réintroduise pas.
  `relay-check.sh` (§9c) le rappelle par un WARNING signal-only si le fix sécu atterrit sans pattern
  enregistré ; le déclencheur est déterministe, la puce reste **curatée** (jamais auto-écrite).

### 4c. Trace des décisions architecturales (rôle « Architecte connaissance »)

Une **décision archi** (nouvelle dépendance, nouveau projet, nouvelle interface/abstraction, câblage DI)
est souvent prise **implicitement** dans un commit, sans être tracée → la connaissance se perd (*pourquoi*
ce choix, *quelles alternatives rejetées*, *sous quelle condition réviser*). Même famille de trigger que
§4b : un **grep déterministe** (`[decision_surface]` de `rules.conf`) détecte un changement structurel dans
le diff stagé ; si **aucune** entrée `## DEC-` n'a été ajoutée à `docs/context/DECISIONS.md` dans le même
commit, `relay-check.sh` (§11) émet **un WARNING signal-only** « trace cette décision ».

- **Signal-only, calibration étroite** : l'architecture est un jugement → le déterministe **rappelle**,
  l'humain **décide** et **rédige** la décision (jamais auto-écrite). Les marqueurs excluent la routine
  (migration, test, refacto) pour éviter le bruit. **Token-négatif** (grep, miroir §9b/§9c).

### 4d. Mémoire des patterns de régression (rôle « Auditeur qualité »)

Le Regression Shield (`[forbidden_patterns]`, ERREUR) bloque les patterns **déjà déclarés** interdits,
mais reste **aveugle aux bugs neufs**. Couche d'auto-alimentation : après avoir corrigé un bug (un finding
**non-sécu** de `KNOWN_ISSUES.md` passé `✅ RÉSOLU`), enregistre **un pattern concret appris** dans la
section `[regression_warn]` de `rules.conf` (tier **WARNING**, scanné par `relay-check §7b`) pour que la
session suivante ne le réintroduise pas. `relay-check §12` le rappelle par un WARNING signal-only si le
fix atterrit sans pattern ; déterministe (grep), puce **curatée** (jamais auto-écrite). « Pas de pattern
applicable » (bug de logique/timing) est légitime — le trigger invite, ne harcèle pas. *(Partition propre
avec §9c : les fix **sécu** vont dans `SECURITY_RULES.md §Patterns appris`, pas ici → zéro double-fire.)*

---

## 5. Escalade métier (Pilier 9)

Si une règle métier est absente/ambiguë dans la doc : poser `ESCALADE_METIER:` dans le `TASK[]` et
**s'arrêter**. Le commit reste bloqué tant que `REPONSE_HUMAINE:` n'est pas renseignée. On ne devine pas une
règle métier sensible (paie, congé, facturation, sécurité…).

---

## 6. Clôture de session — checklist obligatoire

```
□1 Build et tests passent ; dire ce qui n'a pas été essayé        si code modifié
□2 SESSIONS_LOG.md : ce qui a été fait, les preuves, ce qui reste
□3 STATE.md, DECISIONS.md, KNOWN_ISSUES.md : seulement si l'état, une décision ou un défaut a changé
□4 NEXT_SESSION.md : tâches ouvertes et plan ; l'historique part dans SESSIONS_ARCHIVE.md, déplacé et non effacé
□5 Une leçon utile à la suite, ou une règle retirée (anti-inflation) ; sinon laisser la section « Retour expérience »
   vide : `relay-check.sh` exige son titre
□6 relay-check.sh → aucune ligne ❌, et aucune alerte « trop lourde » ou « périmée »
□7 git commit (+ push si l'user le demande), puis relire `git log -1` : un commit refusé se voit là
□8 si bump VERSION (canonique uniquement) → entrée CHANGELOG.md ajoutée (Keep a Changelog)
```

> **Avant une mise en ligne** : `relay-decisions.sh <branche ou étiquette>` dit quelles décisions codées manquent dans la version.
> Une décision faite sur la branche de développement peut être absente d'une branche de version.

> **□8 ne concerne que le dépôt canonique RELAY** : tout bump de `VERSION` doit s'accompagner d'une
> entrée `CHANGELOG.md` (source unique du delta affiché par `relay-update.sh --check` aux consommateurs).
> Les projets consommateurs ne bumpent pas `VERSION` (ils la reçoivent par propagation) → □8 = N/A.

---

## 6c. Audit d'alignement (anti-dérive)

> Surtout pour un projet porté par une seule personne avec une grande vision. Question posée : « l'effort récent sert-il les vrais
> utilisateurs, ou la vision s'étend-elle plus vite que ce qui la porte ? »

**Quand**, avant de planifier :
- toutes les 8 séances environ. STATE.md porte `dernier audit d'alignement : #NNN` ; `relay-brief.sh` dit quand il est dû
  (`RELAY_AUDIT_EVERY` pour changer le rythme ; rien ne s'affiche si le projet ne numérote pas ses séances) ;
- quand le cap change, ou quand un livrable promis est repoussé 3 séances de suite.

**Comment** :
1. **Mesurer d'abord** l'usage réel (le projet fournit sa mesure, en lecture seule). Sans mesure, ne conclure ni « utilisé » ni « inutilisé ».
2. Verdict en une ligne : `aligné` ou `dérive`. En cas de dérive : nommer ce qui prend l'énergie, ce qui attend, et **une** action.
3. Mettre à jour le numéro dans STATE.md.

---

## 7. Anti-inflation (Pilier 11)

Chaque §Suggestion ajoute **au plus une** règle, OU en retire/fusionne une. `relay-check.sh --density`
mesure le ratio règles-univers / règles-récentes : une règle « dormante » est soit un garde-fou silencieux
(à garder), soit une règle situationnelle oubliée (à retirer) — décision humaine, jamais automatique.

### 7.1 Pool « candidat » — promotion sur 2ᵉ déclencheur (human-gated)

> **Problème résolu** : « au plus une règle par §Suggestion » n'empêche pas une règle d'entrer dès le
> **1ᵉʳ** cas vécu (une règle née d'un seul incident). Une règle situationnelle d'une session unique
> peut s'auto-promouvoir en règle du ruleset. Le pool impose un **2ᵉ déclencheur indépendant**.

**Cycle de vie d'une règle versionnée `vN.N` :**

1. **Candidate** (`trigger-count=1`) — toute §Suggestion entre ici, **jamais** directement au ruleset
   actif. Elle reste un *acquis de session* tant qu'un seul cas la justifie.
2. **Promotion** — une candidate ne rejoint le **ruleset actif** (= règle formalisée dans ce protocole,
   §1-§8) qu'à la réunion de **deux conditions** :
   - **2ᵉ déclencheur indépendant** : un second finding/cas vécu dans **une autre session** (ou un autre
     contexte) confirme le besoin — pas une re-citation du même cas.
   - **+ confirmation humaine explicite** : la vision RELAY **interdit l'auto-promotion**. Aucun script
     ne promeut ; seul un humain valide le passage candidate → ruleset.
3. **Retrait/fusion** — orthogonal (cf. jauge de densité ci-dessus) : décision humaine, jamais auto.

**Pool des candidates** (registre) → `docs/rules/RELAY_RULE_POOL.md`. Chaque entrée :
`vN.N | trigger-count=N | sessions=[…] | statut=candidate|promue | résumé`.

**Garde `--density`** : `relay-check.sh --density` émet un **warning** (exit 0, **jamais** bloquant) si
un `vN.N` est cité comme **règle du ruleset actif** (présent dans `RELAY_PROTOCOL.md` §1-§8) **sans**
entrée `promue` correspondante dans le pool. C'est un signal « règle entrée sans franchir le pool »,
pas un enforcement — la décision reste humaine.

---

## 8. Spécificités projet → fichier d'instance (PAS ici)

> Ce protocole (§0-§7) est **100 % portable** et entièrement propagé par `relay-update.sh`.
> Les particularités du projet courant (repos mono/multi, stack, priorités absolues) vivent dans
> **`docs/context/RELAY_PROJECT_DNA.md`** (instance, jamais propagé) — **jamais dans ce fichier**,
> afin que la propagation du moteur n'écrase aucune donnée de projet.
>
> Rappel `relay-check.sh` : mono-repo → `--strict` sans `--companion-repo` ; multi-repo →
> `--companion-repo=<path>` (hash commits du 2ᵉ repo).
