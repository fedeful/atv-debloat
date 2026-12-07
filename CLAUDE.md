@AGENTS.md

## Note per Claude Code

- Skill del progetto: **tv-shell** (ADB e script in `bin/`) e **tv-remote** (telecomando di rete, `uv run`).
  Con ADB attivo preferisci tv-shell: puo' leggere lo schermo, il telecomando di rete no.
- Non vedi lo schermo del TV: prima di ogni passo nei menu leggi lo schermo con `bin/tv.sh screen` / `toggles`;
  senza ADB chiedi all'utente cosa compare, una domanda alla volta.
- I codici di abbinamento compaiono solo sul TV: chiedili all'utente e passali a `pair` via stdin.
