---
name: tv-remote
description: Network remote for Android TV (remote/remote.py, run with uv) that works even without ADB. Use it to pair the Mac with the box, turn it on/off, press keys, open links, find out whether the box is on and which app is open, especially when ADB debugging is not on (e.g. after a factory reset). With ADB on, prefer the tv-shell skill, which can also read the screen.
---

# Network remote (no ADB)

Uses the Android TV remote service (ports 6466/6467), the same one as the Google TV phone app.
Run it with `uv`, which installs the dependency declared in the script by itself: **don't create a venv or
requirements**.

```bash
uv run remote/remote.py status
uv run remote/remote.py key HOME DOWN OK      # HOME BACK OK UP DOWN LEFT RIGHT POWER VOL_UP VOL_DOWN MUTE SETTINGS PLAY
uv run remote/remote.py url https://www.youtube.com
```

Address: `TV_IP` or the `.tv.env` file. Boxes on the network: `dns-sd -B _androidtvremote2._tcp local.` (current
protocol) and `dns-sd -B _androidtvremote._tcp local.` (old protocol).

## Pairing (once, or after a box reset)

Pairing asks for a code that appears **on the TV screen**: the user has to read it and tell you.
`pair` reads the code from stdin, so in a non-interactive session pass it like this:

```bash
echo "<CODE>" | uv run remote/remote.py pair         # 6-character code
echo "<CODE>" | uv run remote/remote.py pair --v1    # old protocol: 4-character code
```

Ask the user for the code **after** starting the pairing: run it in the background, ask for the code and pass it to
the process, or start `pair` when the user already has the code in front of them (the code expires if pairing
restarts).

## Which protocol

- Freshly reset box / initial setup: the remote service may still be the **old** one (mDNS `_androidtvremote._tcp`,
  4-character code) → use `--v1` (only `pair` and `key`).
- After the first Play Store update it switches by itself to the **current** protocol (`_androidtvremote2._tcp`,
  6-character code) → no `--v1`.
- If `certificate unknown` appears, the box forgot the pairing (it happens when the initial setup restarts): run
  `pair` again.

## Limits to know

- **It can't see the screen.** Ask the user what is shown, one step at a time, or enable ADB and use **tv-shell**.
- During the initial setup the box **blocks** the network remote while it looks for the Bluetooth remote;
  the BACK key restarts the setup and wipes the pairing.
- The certificate is in `~/.config/androidtv-remote/` (`ATV_CONFIG_DIR` to change it): **never** copy it into the
  repo or share it, whoever has it controls the TV.
