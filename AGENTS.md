# AGENTS.md

Instructions for AI agents working on this repo.

## What it is

Tools to control Android TV devices **without a physical remote** and to clean them up with **per-device
profiles**. Reference profile, verified: TIMVISION BOX (Sagemcom DTIW3930, Android 12, TIM firmware with a locked
bootloader). Code, documentation and messages are in **English**: keep it that way.

## Layout

```
bin/_lib.sh                 shared helpers (TV_IP / .tv.env, ADB connection, wait for boot)
bin/tv.sh                   ADB control: keys, apps, links, text, reading/tapping the screen
bin/debloat.sh              cleanup engine: applies a profile (--list --dry-run --verify --restore --level)
profiles/*.conf             profiles: detection, packages to remove (with level), protected, settings
docs/new-profile.md         how to create and verify a profile
docs/timvision-box.md       TIMVISION BOX notes: Google Home install, privacy, limits
CONTRIBUTING.md             rules for contributions and PRs (repo open to contributions)
.github/pull_request_template.md   PR checklist
.github/workflows/check.yml        CI: syntax, ShellCheck, profile --check, Python compile
remote/remote.py            network remote without ADB (current protocol and --v1), run with uv
.claude/skills/tv-shell     skill: using the shell scripts
.claude/skills/tv-remote    skill: using the network remote
```

## Commands

```bash
bin/tv.sh status                       # first check: does the box answer over ADB?
bin/debloat.sh --list                  # detected profile and package state
bin/debloat.sh --dry-run               # what the cleanup would do
uv run remote/remote.py status         # network remote
bash -n bin/*.sh                       # syntax check
bin/debloat.sh --check                 # profile check, no device needed (also runs in CI)
uv run python -m py_compile remote/remote.py
```

Local configuration: `.tv.env` with `TV_IP=<ip>` (ignored by git). Pairing certificates:
`~/.config/androidtv-remote/`.

## Conventions

- **Shell first.** Anything that can be done with `adb` goes in the `bin/` scripts (bash compatible with **macOS
  3.2**: no `${var^^}`, associative arrays, `mapfile`). Python only where truly needed (remote protocol with TLS and
  protobuf).
- **No venv or requirements.** Python dependencies are declared in the script (`# /// script` block, PEP 723) and
  it is run with `uv run`. A single dependency: `androidtvremote2`.
- No IPs, MACs, emails or other personal data in code or docs: the address comes from `TV_IP`.
- Every change that touches the box must be **tested on the box** and, if it concerns apps or settings, verified
  **after a reboot**.

## Safety rules (non-negotiable)

1. System apps: **only** `pm uninstall --user 0` (reversible with `cmd package install-existing`).
   **Never** `pm disable-user`: the TIM firmware re-enables them at every boot.
2. **Order matters**: operator installers must be removed first (on the TIMVISION BOX
   `com.sagemcom.ota.apkinstaller`), otherwise they reinstall the rest. The engine removes the specific profile's
   entries before those of the included profile.
3. Hardware components go in the profile's `PROTECT` (e.g. the other `com.sagemcom.*`, `com.broadcom.*`).
   Never remove a `PROTECT` entry to let an item through.
4. **Never** factory reset, `wipe`, `flash`, `fastboot`, bootloader unlock or exploits without an explicit user
   request. A reset brings back TIM's initial setup, which requires a physical remote.
5. **Never** publish or commit: certificates (`*.pem`), `.tv.env`, APK/APKM files (third-party copyright), images.
6. Manually installed APKs: verify the signature with `apksigner verify --verbose --print-certs` before installing.
   For Google apps: "Verified for SourceStamp: true" with stamp signer = Google Play
   (`3257d599…bd6d`, see docs/timvision-box.md).
7. For actions the user can't easily undo (reboots while in use, installs, removals) ask for confirmation, unless
   the user already asked for them explicitly.

## Profiles

- A new profile starts with `PROFILE_STATUS="unverified"` and becomes `verified` only after `--verify` (reboot,
  nothing comes back) and `--restore` have been tested on a real device. Procedure: `docs/new-profile.md`.
- Levels: `safe`, `recommended` (default), `advanced`.
- Lists written by us: **don't copy** lists from other projects with different licenses (e.g. UAD-ng, GPL-3.0).
- `.conf` files are executed by bash: they must contain **only variable assignments**. `check_profile` in
  `bin/debloat.sh` checks this before loading them (allowed variables, no expansions): don't weaken it. Review
  every profile proposed by others before accepting it: a command hidden in there would run on the user's computer.

## Already verified (don't redo from scratch)

- The bootloader is locked (`ro.boot.flash.locked=1`, verified boot `green`): no alternative firmware.
  No "clean" Android TV firmware exists for this model.
- Real Google TV can't be installed; Google's **Android TV Home** (`com.google.android.tvlauncher`, "Android 10+"
  variant) can, with `-i com.android.vending` so that the Play Store updates it.
- The carousel at the top of the Google Home comes from Google's servers: it can't be turned off without root.
- The remote service of a freshly reset box uses the old protocol (v1, JSON); it updates itself to v2.
- Samsung (Tizen) and LG (webOS) are not Android: out of scope for this repo.
