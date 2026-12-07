---
name: tv-shell
description: Gestire un dispositivo Android TV via ADB con gli script shell della repo (bin/tv.sh, bin/debloat.sh, profiles/). Usala per premere tasti, aprire app o link, leggere e toccare lo schermo senza vederlo, elencare app, riavviare, e per ripulire o ripristinare un dispositivo con un profilo (es. TIMVISION BOX) o crearne uno nuovo. Richiede il debug ADB attivo sul box; se ADB non e' disponibile usa la skill tv-remote.
---

# Gestione del box via ADB (shell)

Tutti i comandi si lanciano dalla radice della repo. L'indirizzo del box viene da `TV_IP` o dal file `.tv.env`
(`TV_IP=...`, escluso da git). Se manca, chiedilo all'utente o cercalo con `dns-sd -B _androidtvremote2._tcp local.`.

## Prima di tutto

```bash
bin/tv.sh status
```

- `box ... non raggiungibile` → ADB spento: l'utente deve attivare *Opzioni sviluppatore → Debug USB* (vedi README),
  oppure passa alla skill **tv-remote**.
- `chiede l'autorizzazione` → l'utente deve accettare "Consenti sempre da questo computer" sul TV.

## Muoversi nell'interfaccia senza vedere lo schermo

Lavora a piccoli passi e **verifica ogni passo leggendo lo schermo**:

```bash
bin/tv.sh screen              # testi visibili
bin/tv.sh toggles             # interruttori: "ON " / "off" + etichetta
bin/tv.sh tap "Testo esatto"  # tocca un elemento visibile
bin/tv.sh find "Testo"        # scorre in giu' fino a trovarlo, poi tocca
bin/tv.sh key HOME | BACK | OK | UP | DOWN | LEFT | RIGHT | ...
bin/tv.sh open <pacchetto>    # es. com.google.android.youtube.tv
bin/tv.sh url <link>
bin/tv.sh type "testo"
bin/tv.sh apps                # app installate dall'utente
bin/tv.sh reboot              # riavvia e aspetta la fine dell'avvio
```

I testi dei menu sono in **italiano** (es. "Preferenze del dispositivo", "Utilizzo e diagnostica").
Per aprire direttamente una schermata: `bin/tv.sh activity <componente|azione>`, per esempio
`com.android.tv.settings/.MainSettings`, `com.google.android.tvlauncher/.settings.HomeScreenSettingsActivity`
o l'azione `com.google.android.gms.settings.ADS_PRIVACY`. Le procedure di privacy sono nel README ("Privacy").

## Pulizia con i profili

```bash
bin/debloat.sh --list              # SEMPRE prima: profilo riconosciuto e stato dei pacchetti
bin/debloat.sh --dry-run           # cosa farebbe
bin/debloat.sh                     # applica (livello di default: consigliato)
bin/debloat.sh --verify            # riavvia e controlla che niente ricompaia: fallo dopo ogni applicazione
bin/debloat.sh --restore           # rimette tutto com'era
```

Opzioni: `--profile <nome>` (default `auto`), `--level sicuro|consigliato|avanzato`. Sul TIMVISION BOX l'utente
ha scelto `--level avanzato` (aggiornamenti firmware TIM bloccati).

Dispositivo senza profilo: il motore usa `android-tv-generic` (solo voci prudenti). Per crearne uno specifico segui
`docs/nuovo-profilo.md`: raccogli i pacchetti, scrivi il profilo come "da verificare", prova `--dry-run`, applica,
`--verify`, `--restore`, e solo allora segnalo "verificato".

## Regole (importanti)

- Per togliere app di sistema usa **solo** `pm uninstall --user 0`. **Mai** `pm disable-user`: il firmware TIM
  riattiva le app disattivate a ogni avvio.
- **`com.sagemcom.ota.apkinstaller` va tolto per primo**: se resta attivo reinstalla le app TIM e promozionali.
- **Non toccare** i pacchetti in `PROTECT` (sul TIMVISION BOX: gli altri `com.sagemcom.*`, `com.broadcom.*`):
  fanno funzionare l'hardware.
- **Mai** reset di fabbrica, `wipe`, `flash`, `reboot bootloader` o modifiche alla partizione di sistema senza una
  richiesta esplicita dell'utente: il bootloader e' bloccato e un reset riporta la configurazione iniziale TIM, che
  pretende un telecomando fisico.
- Aggiungendo un pacchetto, mettilo nel profilo giusto (`profiles/*.conf`) con livello e descrizione in italiano,
  poi `--verify`. Le voci valide per tutti vanno in `android-tv-generic.conf`, solo se davvero innocue ovunque.
- Samsung (Tizen) e LG (webOS) non sono Android: questi strumenti non funzionano.
- Gli APK installati a mano (es. la Home Google) vanno verificati con `apksigner verify --verbose --print-certs`
  prima dell'installazione (vedi README).
