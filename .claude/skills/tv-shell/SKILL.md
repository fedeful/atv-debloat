---
name: tv-shell
description: Manage an Android TV device over ADB with the repo's shell scripts (bin/tv.sh, bin/debloat.sh, profiles/). Use it to press keys, open apps or links, read and tap the screen without seeing it, list apps, reboot, and to clean up or restore a device with a profile (e.g. TIMVISION BOX) or create a new one. Requires ADB debugging on the box; if ADB is not available use the tv-remote skill.
---

# Managing the box over ADB (shell)

Run every command from the repo root. The box address comes from `TV_IP` or the `.tv.env` file
(`TV_IP=...`, ignored by git). If it is missing, ask the user or find it with `dns-sd -B _androidtvremote2._tcp local.`.

## First of all

```bash
bin/tv.sh status
```

- `box ... not reachable` → ADB is off: the user must enable *Developer options → USB debugging* (see README),
  or switch to the **tv-remote** skill.
- `asking for authorization` → the user must accept "Always allow from this computer" on the TV.

## Moving through the UI without seeing the screen

Work in small steps and **check every step by reading the screen**:

```bash
bin/tv.sh screen              # visible text
bin/tv.sh toggles             # switches: "ON " / "off" + label
bin/tv.sh tap "Exact text"    # taps a visible element
bin/tv.sh find "Text"         # scrolls down until found, then taps
bin/tv.sh key HOME | BACK | OK | UP | DOWN | LEFT | RIGHT | ...
bin/tv.sh open <package>      # e.g. com.google.android.youtube.tv
bin/tv.sh url <link>
bin/tv.sh type "text"
bin/tv.sh apps                # user-installed apps
bin/tv.sh reboot              # reboots and waits for boot to complete
```

Menu labels follow the TV's language (the TIMVISION BOX is in **Italian**, e.g. "Preferenze del dispositivo",
"Utilizzo e diagnostica"): always read them with `screen` before tapping.
To open a screen directly: `bin/tv.sh activity <component|action>`, for example
`com.android.tv.settings/.MainSettings`, `com.google.android.tvlauncher/.settings.HomeScreenSettingsActivity`
or the action `com.google.android.gms.settings.ADS_PRIVACY`. Privacy procedures are in `docs/timvision-box.md`.

## Cleanup with profiles

```bash
bin/debloat.sh --list              # ALWAYS first: detected profile and package state
bin/debloat.sh --dry-run           # what it would do
bin/debloat.sh                     # apply (default level: recommended)
bin/debloat.sh --verify            # reboot and check nothing comes back: do it after every apply
bin/debloat.sh --restore           # put everything back
```

Options: `--profile <name>` (default `auto`), `--level safe|recommended|advanced`. On the TIMVISION BOX the user
chose `--level advanced` (TIM firmware updates blocked).

Device without a profile: the engine uses `android-tv-generic` (conservative entries only). To create a specific one
follow `docs/new-profile.md`: gather the packages, write the profile as "unverified", run `--dry-run`, apply,
`--verify`, `--restore`, and only then mark it "verified".

## Rules (important)

- To remove system apps use **only** `pm uninstall --user 0`. **Never** `pm disable-user`: the TIM firmware
  re-enables disabled apps at every boot.
- **`com.sagemcom.ota.apkinstaller` must be removed first**: if it stays, it reinstalls the TIM and promo apps.
- **Don't touch** the packages in `PROTECT` (on the TIMVISION BOX: the other `com.sagemcom.*`, `com.broadcom.*`):
  they drive the hardware.
- **Never** factory reset, `wipe`, `flash`, `reboot bootloader` or modify the system partition without an explicit
  user request: the bootloader is locked and a reset brings back TIM's initial setup, which requires a physical
  remote.
- When adding a package, put it in the right profile (`profiles/*.conf`) with level and description in English,
  then `--verify`. Entries valid for everyone go in `android-tv-generic.conf`, only if truly harmless everywhere.
- Samsung (Tizen) and LG (webOS) are not Android: these tools don't work.
- Manually installed APKs (e.g. the Google Home) must be verified with `apksigner verify --verbose --print-certs`
  before installing (see `docs/timvision-box.md`).
