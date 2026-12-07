# Creating a profile for a new device

A profile is a `profiles/<brand-model>.conf` file that tells the engine (`bin/debloat.sh`) **how to recognize** the
device, **what to remove** and **what never to touch**. Test it on a real device before publishing it.

## 1. Gather information

With ADB enabled (see README):

```bash
bin/tv.sh status
adb -s "$TV_IP:5555" shell getprop ro.product.manufacturer      # for MATCH_MANUFACTURER
adb -s "$TV_IP:5555" shell getprop ro.product.model             # for MATCH_MODEL
adb -s "$TV_IP:5555" shell pm list packages -s | sort           # system apps
adb -s "$TV_IP:5555" shell pm list packages -3 | sort           # installed apps (often preinstalled by the operator)
adb -s "$TV_IP:5555" shell cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.HOME
```

To find out what a package does: `adb shell dumpsys package <package> | grep -E "codePath|versionName|installer"`.
Apps in `/system/priv-app` are part of the system; those in `/data/app` were installed later.

## 2. Write the profile

Start from `profiles/timvision-dtiw3930.conf` as an example. Rules:

- **`INCLUDE="android-tv-generic"`** to inherit the conservative entries that apply to every device.
- **One entry per line**: `"package | level | description"`.
  - `safe`: no visible effect (telemetry, promos, preinstalled games)
  - `recommended`: removes a rarely used feature, or the operator's app
  - `advanced`: has consequences you need to know about (system updates, original Home)
- **Order matters**: put the operator's installers first, otherwise they reinstall the rest.
- **`PROTECT`**: regular expressions for the packages that drive the hardware (video/audio drivers, remote, LED,
  Wi-Fi). The engine skips them even if they end up in a list by mistake.
- If you remove the original Home, set `HOME_ACTIVITY` (the new one) and `RESTORE_HOME` (the original).
- `PROFILE_STATUS="unverified"` until you have completed step 3.

## 3. Test on the device

```bash
bin/debloat.sh --profile <name> --list       # are detection and entries right?
bin/debloat.sh --profile <name> --dry-run
bin/debloat.sh --profile <name>              # apply
bin/debloat.sh --profile <name> --verify     # reboots: NOTHING must come back
```

If something comes back after the reboot, a component is reinstalling it: look for it
(`adb shell dumpsys package <package> | grep installer` tells you who installed it), remove it **before** the
others and try again. Also check that the Home, the remote and video playback work.

Finally, try `--restore` and check that the device goes back to how it was.

## 4. Publish

- Set `PROFILE_STATUS="verified"` and add a comment at the top of the file with model, Android version, firmware
  version (`getprop ro.build.display.id`) and what you found.
- **Write the list yourself**: don't copy lists from projects with different licenses (e.g. GPL).
- Don't include serial numbers, MAC or IP addresses, or APK files.
