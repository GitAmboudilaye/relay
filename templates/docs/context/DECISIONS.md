# DECISIONS.md — {{PROJECT_NAME}}

> Décisions architecturales et métier prises au fil des sessions.
> Format : choix retenu + alternatives rejetées + condition de révision.
> Ne pas documenter les implémentations (→ STATE.md) ni les bugs (→ KNOWN_ISSUES.md).

---

## Template pour nouvelle décision

```markdown
## DEC-XXX — Titre court (YYYY-MM-DD)

État : décidée

**Choix :** [Ce qui a été retenu]
**Alternatives rejetées :**
- [Option A] → rejeté : [raison]
- [Option B] → rejeté : [raison]

**Condition de révision :** si [condition concrète] → [action à envisager]
```

**État** (facultatif, conseillé si l'on livre des versions) : `décidée`, puis ``codée `<hash>` ``, puis ``en ligne `<hash>` (version)``, ou
`abandonnée`. Avant une mise en ligne, `./docs/scripts/relay-decisions.sh <branche>` liste ce qui manque dans la version.
