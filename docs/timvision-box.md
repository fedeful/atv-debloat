# TIMVISION BOX (Sagemcom DTIW3930)

Profile `timvision-dtiw3930`. It removes TIMVISION and the TIM Home, setup, telemetry, support, line management,
operator remote management (Movenda), the TIMVISION CDN, channel scan, games and preinstalled promotional apps, and
sets Google's Android TV Home (install it first, see below).

The box is sold in Italy, so its menus are in Italian: the labels below are given in Italian, with the English
meaning.

## Field notes

- **`pm disable-user` is not enough**: the TIM firmware re-enables disabled apps at every boot.
- **`com.sagemcom.ota.apkinstaller` must be removed first**: it is the channel TIM uses to install and reinstall its
  apps. If it stays, the next sync puts everything back.
- **Full cleanup with `--level advanced`**, after installing the Google Home: it also removes the TIM Home
  (TIMVISION) and `com.sagemcom.ota`, i.e. no more TIM firmware updates (stalled since April 2025). Apps keep
  updating from the Play Store. At the default level the TIM Home stays installed, so the box is never left
  without a Home.

## Installing Google's Android TV Home

It is not part of the TIM firmware. Download "Android TV Home" from APKMirror, **"Android 10+" variant** (the "12L+"
one does not work on Android 12): it is an `.apkm` file, i.e. a zip to extract. **Before installing, check it is the
original distributed by Google Play** with `apksigner`, part of the Android build-tools
(`brew install --cask android-commandlinetools`, then `sdkmanager "build-tools;35.0.0"`; needs Java,
`brew install openjdk`):

```bash
apksigner verify --verbose --print-certs base.apk
#  "Verified for SourceStamp: true"
#  Source Stamp Signer SHA-256: 3257d599a49d2c961a471ca9843f59d341a405884583fc087df4237b733bbd6d   (Google Play)
#  Signer #1: O=Google Inc.  SHA-256: d53185b68f049093851b761d124edc25ab3d179dc232e7575d45d020e5d6613e
adb install-multiple -r -i com.android.vending base.apk split_config.it.apk split_config.en.apk split_config.xhdpi.apk
bin/debloat.sh
```

The Play Store stamp covers the whole file: a modified version would fail the check. `-i com.android.vending`
registers it as installed by the Play Store, which then keeps it updated. This applies to any operator box without
the Google Home.

## Privacy (by hand, once after every reset)

These three settings can't be changed with a command: they are tapped on screen, which `tv.sh` can do remotely.

```bash
# 1. Usage & diagnostics = Off
bin/tv.sh activity com.android.tv.settings/.MainSettings
bin/tv.sh tap "Preferenze del dispositivo"; bin/tv.sh find "Utilizzo e diagnostica"
bin/tv.sh toggles                 # if it is "ON":  bin/tv.sh tap "On"
# 2. Delete advertising ID
bin/tv.sh activity com.google.android.gms.settings.ADS_PRIVACY
bin/tv.sh tap "Elimina ID pubblicità"; bin/tv.sh screen     # then confirm with the button of the same name
# 3. Home screen previews = Off
bin/tv.sh activity com.google.android.tvlauncher/.settings.HomeScreenSettingsActivity
bin/tv.sh toggles                 # if "ON":  bin/tv.sh tap "Attiva anteprime video" (and audio)
```

## What can't be done (and why)

- **Clean firmware, real Google TV or Linux**: the bootloader is locked and boot is verified. The box only accepts
  firmware signed by TIM/Sagemcom, and no alternative firmware exists for this model.
- **Removing the carousel at the top of the Google Home**: the Home downloads it from Google's servers, with no
  switch to turn it off.
- **System security updates**: only TIM can provide them (stalled since April 2025), and the cleanup blocks them.
  Apps (WebView, Google services, streaming) keep updating from the Play Store.
- **Factory reset without a remote**: TIM's initial setup asks to pair a Bluetooth remote. You need a remote or a
  USB keyboard; then re-enable ADB and run the cleanup again.
