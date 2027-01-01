# NEXT_SESSION.md — {{PROJECT_NAME}}

> Dernière mise à jour : {{TODAY}} (initialisation RELAY Framework)
> Sessions archivées → `docs/context/SESSIONS_ARCHIVE.md`

---

## ⚡ PROTOCOLE DE RELAIS — À lire ET appliquer à chaque session

> **Ce protocole s'applique à CHAQUE session sans exception.**
> Source canonique : `docs/rules/RELAY_PROTOCOL.md`

- **Ouverture** : `relay-brief.sh`, puis ce fichier. Vérifier dans le code chaque tâche `[assumed]` avant de la retenir.
- **Plan** : retenir ce qui tiendra avec ses essais et sa clôture (repère : 3 points, S=0,5 M=1 L=2). Exposer, attendre l'accord.
- **Pendant** : mettre ce fichier à jour après chaque tâche finie ; une séance peut être coupée.
- **Clôture** : essais, `SESSIONS_LOG.md`, ce fichier, `relay-check.sh` sans ligne ❌, commit, relire `git log -1`.
- **Taille** : 200 lignes et 40 Ko au plus. L'historique part dans `SESSIONS_ARCHIVE.md`.

---

## ⚡ Plan session suivante (70% contexte)

### Ce qui a été fait ✅ (session {{TODAY}} — initialisation)

TASK[RELAY-INIT] status=done effort=S depends=[] owner=session
> Structure RELAY initialisée : relay-check.sh, stale-detector.sh, pre-commit hook, NEXT_SESSION.md, {{INSTR_FILE}}, docs/ structure.

### Ce qui reste ❌

TASK[SETUP-ENV] status=pending effort=M depends=[] owner=session [assumed]
> Configurer l'environnement de développement. §TODO : remplacer par les vraies tâches.

TASK[SETUP-DB] status=pending effort=M depends=[SETUP-ENV] owner=session [assumed]
> Initialiser la base de données / infrastructure.

### Plan session suivante (70%)

MRS : vérifier que SETUP-ENV et SETUP-DB ne sont pas déjà faits.
Calcul 70% : SETUP-ENV(M=1) + SETUP-DB(M=1) = 2 → tient dans une session.
BUDGET SESSION : 2 pts.

Tâches retenues (70%) : SETUP-ENV → SETUP-DB
Reporté (30%) : rien pour l'instant.

---

## Retour expérience — INITIALISATION ({{TODAY}})

### Ce qui a été fait
- Structure RELAY initialisée. Remplacer cette section par les vrais retours à la fin de la première session.

### Suggestion amélioration protocole
- [À remplir : 1 amélioration OU 1 règle retirée/fusionnée par session — anti-inflation]

---

## Règles absolues rappel

- [À remplir : règles projet-spécifiques]
- relay-check.sh → lancer avant chaque commit
- `[stale?]` → jamais planifier sans grep de vérification
- 70% = réserver du contexte pour la clôture (STATE, LOG, §Retour, push)
