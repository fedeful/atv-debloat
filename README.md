# atv-debloat

Control an **Android TV device without its physical remote** from your computer, and **clean it up** (operator
apps, preinstalled games, promos, telemetry) with per-device profiles. Just `adb` and shell, no third-party apps.

| Profile | Device | Status |
|---|---|---|
| `android-tv-generic` | any Android TV / Google TV (conservative entries only) | verified |
| `timvision-dtiw3930` | TIM's TIMVISION BOX (Sagemcom DTIW3930, Android 12): [notes](docs/timvision-box.md) | verified |

> Personal project, **not affiliated** with TIM, Sagemcom, Google or any other manufacturer mentioned; names are
> trademarks of their owners. Use at **your own risk**. Every change is reversible (`--restore` or a factory reset).

## Quick start

You need macOS or Linux with `adb` (`brew install --cask android-platform-tools`, or `sudo apt install adb`), and
the box on the same network. On the TV, enable ADB once: *Settings → Device Preferences → About* → press **Build**
7 times → back → **Developer options → USB debugging** = on (it also enables ADB over the network).

```bash
echo "TV_IP=192.168.1.50" > .tv.env   # your box's address (this file is ignored by git)
bin/tv.sh status                      # does the box answer?
bin/debloat.sh --list                 # detected profile and package state
bin/debloat.sh --dry-run              # what it would remove
bin/debloat.sh                        # apply
bin/debloat.sh --verify               # reboot and check nothing came back
```

Undo everything with `bin/debloat.sh --restore`.

## Tools

- **`bin/tv.sh`**: remote control over ADB: keys, apps, links, text, and it can **read and tap the screen**
  (`screen`, `toggles`, `tap "Text"`). Run it without arguments to list all commands.
- **`bin/debloat.sh`**: applies a profile. Apps are removed with `pm uninstall --user 0`, so they stay on the
  read-only system partition and can always be restored. Each entry has a level, chosen with
  `--level safe | recommended (default) | advanced`. Hardware packages are protected and never touched.
- **`remote/remote.py`**: network remote that works **without ADB** (e.g. right after a factory reset), using the
  same service as the Google TV phone app. Needs [`uv`](https://docs.astral.sh/uv/):
  `uv run remote/remote.py pair`, then `status`, `key HOME OK`, `url <link>`. Add `--v1` on a freshly reset box
  (4-character pairing code). The pairing certificate in `~/.config/androidtv-remote/` lets anyone who holds it
  control the TV: **don't share it**.

Samsung (Tizen) and LG (webOS) TVs are not Android: these tools don't work on them.

## Contributing

New device profiles are the most useful contribution: see [CONTRIBUTING.md](CONTRIBUTING.md) and
[docs/new-profile.md](docs/new-profile.md).

## License

MIT, see [LICENSE](LICENSE). The network remote uses [`androidtvremote2`](https://github.com/tronikos/androidtvremote2)
by tronikos (Apache-2.0); the `--v1` pairing follows its code-check and certificate implementation. Package lists
are written from scratch on real devices. No third-party files (APKs, firmware) are included.
