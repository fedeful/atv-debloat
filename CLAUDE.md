@AGENTS.md

## Notes for Claude Code

- Project skills: **tv-shell** (ADB and the `bin/` scripts) and **tv-remote** (network remote, `uv run`).
  With ADB on, prefer tv-shell: it can read the screen, the network remote can't.
- You can't see the TV screen: before every step in the menus read the screen with `bin/tv.sh screen` / `toggles`;
  without ADB ask the user what is shown, one question at a time.
- Pairing codes appear only on the TV: ask the user for them and pass them to `pair` via stdin.
