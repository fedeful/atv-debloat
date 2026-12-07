# Contributing

The project is **open to changes and pull requests**: new profiles for other devices, fixes, improvements to the
scripts and documentation.

## What helps

- **Profiles for new devices** (operator boxes, Android TVs by Sony, Philips, TCL, Hisense, Xiaomi...): the most
  valuable contribution. Full procedure in [docs/new-profile.md](docs/new-profile.md).
- **Fixes to existing profiles**: a package that comes back, an entry that breaks something, a firmware update that
  changes package names.
- **Scripts and documentation**: bugs, Linux compatibility, clarifications.

For big changes (new commands, structural changes) open an issue first to discuss it.

## Profile rules

1. **Tested on a real device.** A `verified` profile requires `--dry-run`, apply, `--verify` (reboot, nothing comes
   back) and `--restore`. If you could not test everything, use `PROFILE_STATUS="unverified"`.
2. **Lists written by you.** Don't copy lists from projects with different licenses (e.g. UAD-ng is GPL-3.0,
   incompatible with this repo's MIT license).
3. **Variable assignments only.** `.conf` files are executed by bash: no commands, substitutions (`$(...)`,
   backticks) or `source`. The engine checks them and rejects non-conforming profiles, but manual review is still
   required.
4. **Hardware in `PROTECT`.** Packages that make the device work (drivers, remote, video, audio, Wi-Fi) must be
   protected.
5. **Honest levels.** `safe` only if it has no visible effect; system updates, the original Home and security
   services are at least `advanced`.
6. **No personal data or third-party files**: serial numbers, MAC, IP, email, APK/firmware files.

## Code rules

- **Shell first**: anything done with `adb` belongs in the `bin/` scripts, compatible with macOS bash 3.2 (no
  `${var^^}`, `mapfile`, associative arrays).
- **Python only when essential**, with dependencies declared in the script (PEP 723) and run with `uv run`.
- No third-party apps to install on the device.
- Before the PR: `bash -n bin/*.sh`, `bin/debloat.sh --check` and `uv run python -m py_compile remote/remote.py`
  (the same checks run automatically on GitHub); if you have a device, test the commands you touched.

## Security

If you find a security problem (for example a way to run commands through a profile), **don't open a public
issue**: use GitHub's private reporting (*Security → Report a vulnerability*).

## License

By submitting a contribution you agree that it is distributed under the project's MIT license.
