# atv-debloat

Comandare un dispositivo **Android TV senza telecomando** dal computer, e **ripulirlo** da app dell'operatore,
giochi preinstallati, promozioni e telemetria, con profili per dispositivo. Solo `adb` e shell: niente app di terzi.

Profili disponibili:

| Profilo | Dispositivo | Stato |
|---|---|---|
| `android-tv-generic` | qualsiasi Android TV / Google TV (solo voci prudenti) | verificato |
| `timvision-dtiw3930` | TIMVISION BOX di TIM (Sagemcom DTIW3930, Android 12) | verificato |

Il progetto e' **aperto a modifiche e pull request**, soprattutto profili per nuovi dispositivi: vedi
[CONTRIBUTING.md](CONTRIBUTING.md) e [docs/nuovo-profilo.md](docs/nuovo-profilo.md).

> Progetto personale, **non affiliato** a TIM, Sagemcom, Google o ad altri produttori citati. I nomi sono marchi dei rispettivi proprietari e
> sono citati solo per indicare a quali dispositivi si riferisce il codice. Usa questi strumenti **a tuo rischio**:
> se il box e' in comodato d'uso, verifica il tuo contratto. Tutte le modifiche sono reversibili (`--restore` o reset).

## Cosa serve

- macOS o Linux con `adb`: `brew install --cask android-platform-tools` (Linux: `sudo apt install adb`)
- [`uv`](https://docs.astral.sh/uv/) solo per il telecomando di rete: `brew install uv`
- Box e computer sulla stessa rete

Indica l'indirizzo del box una volta sola:

```bash
echo "TV_IP=192.168.1.50" > .tv.env        # il tuo IP; il file e' escluso da git
dns-sd -B _androidtvremote2._tcp local.    # per trovarlo su macOS (Ctrl+C per uscire)
avahi-browse -rt _androidtvremote2._tcp    # su Linux
```

## Due modi di comandare il box

| | Quando | Puo' leggere lo schermo |
|---|---|---|
| `bin/tv.sh` (ADB) | debug ADB attivo | **si'** |
| `remote/remote.py` (rete) | sempre, anche subito dopo un reset | no |

### 1. Via ADB: `bin/tv.sh`

Attivazione sul TV (una volta, da rifare dopo un reset): *Impostazioni → Preferenze del dispositivo → Informazioni*
→ premi 7 volte **Build** → indietro → **Opzioni sviluppatore → Debug USB** = attivo. Al primo collegamento accetta
"Consenti sempre da questo computer". Il box accetta ADB via rete anche se l'opzione si chiama "Debug USB".

```bash
bin/tv.sh status                  # modello, Android, app in primo piano
bin/tv.sh key HOME DOWN OK        # HOME BACK OK UP DOWN LEFT RIGHT POWER VOL_UP VOL_DOWN MUTE SETTINGS PLAY
bin/tv.sh open com.netflix.ninja  # apre un'app
bin/tv.sh url https://www.youtube.com
bin/tv.sh activity com.android.tv.settings/.MainSettings   # apre una schermata precisa
bin/tv.sh type "ricerca"          # scrive nel campo selezionato
bin/tv.sh screen                  # cosa c'e' scritto sullo schermo
bin/tv.sh toggles                 # interruttori e loro stato
bin/tv.sh tap "Impostazioni"      # tocca un elemento visibile
bin/tv.sh find "Riavvia"          # scorre finche' lo trova e lo tocca
bin/tv.sh shot                    # foto dello schermo (le app con anti-copia escono nere)
bin/tv.sh apps                    # app installate dall'utente
bin/tv.sh reboot                  # riavvia e aspetta la fine dell'avvio
```

### 2. Via rete, senza ADB: `remote/remote.py`

Usa il servizio telecomando di Android TV, lo stesso dell'app Google TV sul telefono. `uv` installa da solo
l'unica dipendenza (`androidtvremote2`), dichiarata dentro lo script.

```bash
uv run remote/remote.py pair              # abbinamento: digita il codice di 6 caratteri mostrato sul TV
uv run remote/remote.py status
uv run remote/remote.py key HOME DOWN OK
uv run remote/remote.py url https://www.youtube.com
```

Appena resettato il box usa il **protocollo vecchio** (codice di 4 caratteri): aggiungi `--v1` a `pair` e `key`.
Dopo il primo aggiornamento dal Play Store passa da solo a quello attuale.

Il certificato di abbinamento sta in `~/.config/androidtv-remote/`. **Non condividerlo**: chi lo possiede puo'
comandare il TV.

> In alternativa, l'app **Google TV** sul telefono fa da telecomando completo, con tastiera e voce.

## Pulizia: `bin/debloat.sh`

```bash
bin/debloat.sh --list        # profilo riconosciuto e stato di ogni pacchetto (presente / tolto / protetto)
bin/debloat.sh --dry-run     # cosa farebbe, senza toccare niente
bin/debloat.sh               # applica (si puo' rilanciare quando si vuole)
bin/debloat.sh --verify      # riavvia e controlla che non sia ricomparso niente
bin/debloat.sh --restore     # rimette tutto cio' che e' stato tolto (a qualsiasi livello) e la Home originale
bin/debloat.sh --check       # controlla i profili, senza dispositivo (per chi contribuisce)

bin/debloat.sh --profile android-tv-generic --dry-run   # profilo scelto a mano (default: riconosciuto in automatico)
bin/debloat.sh --level avanzato                         # sicuro | consigliato (default) | avanzato
```

Ogni voce di un profilo ha un **livello**: *sicuro* (nessun effetto visibile), *consigliato* (toglie una funzione
poco usata o l'app dell'operatore), *avanzato* (conseguenze da conoscere, es. aggiornamenti di sistema).

**Come funziona**: le app sono tolte con `pm uninstall --user 0`. Restano nella partizione di sistema, che e' in sola
lettura, ma per l'utente non esistono: non girano, non si aggiornano e non si vedono. Si rimettono con `--restore` o
con un reset di fabbrica. I pacchetti che fanno funzionare l'hardware sono **protetti** nel profilo: il motore li
salta anche se finiscono per errore in un elenco. Cio' che viene tolto e' annotato in
`~/.config/androidtv-remote/removed/`, cosi' `--restore` e' preciso.

Il profilo generico imposta anche: posizione e scansioni spente, animazioni 0.5x, salvaschermo "Colori" (leggero,
senza Internet) dopo 15 minuti.

### TIMVISION BOX (`timvision-dtiw3930`)

Toglie TIMVISION e la Home TIM, setup, telemetria, assistenza, gestione linea, gestione remota dell'operatore
(Movenda), CDN TIMVISION, ricerca canali, giochi e app promozionali preinstallate; imposta la Home Android TV di
Google (da installare prima, vedi sotto). Scoperte fatte sul campo:

- **`pm disable-user` non basta**: il firmware TIM riattiva a ogni avvio le app disattivate.
- **`com.sagemcom.ota.apkinstaller` va tolto per primo**: e' il canale con cui TIM installa e reinstalla le sue app.
  Se resta attivo, al primo risincronizzo rimette tutto.
- **Pulizia completa con `--level avanzato`**, dopo aver installato la Home Google: toglie anche la Home TIM
  (TIMVISION) e `com.sagemcom.ota`, cioe' niente piu' aggiornamenti firmware TIM (fermi ad aprile 2025). Le app
  continuano ad aggiornarsi dal Play Store. Con il livello di default la Home TIM resta installata, cosi' il box non
  rimane mai senza Home.

### Privacy (a mano, una volta dopo ogni reset)

Queste tre impostazioni non si possono cambiare con un comando: si toccano sullo schermo, anche da remoto.

```bash
# 1. Utilizzo e diagnostica = Off
bin/tv.sh activity com.android.tv.settings/.MainSettings
bin/tv.sh tap "Preferenze del dispositivo"; bin/tv.sh find "Utilizzo e diagnostica"
bin/tv.sh toggles                 # se e' "ON":  bin/tv.sh tap "On"
# 2. Elimina ID pubblicita'
bin/tv.sh activity com.google.android.gms.settings.ADS_PRIVACY
bin/tv.sh tap "Elimina ID pubblicità"; bin/tv.sh screen     # poi conferma con il pulsante omonimo
# 3. Anteprime della Home = Off
bin/tv.sh activity com.google.android.tvlauncher/.settings.HomeScreenSettingsActivity
bin/tv.sh toggles                 # se sono "ON":  bin/tv.sh tap "Attiva anteprime video" (e audio)
```

### Reinstallare la Home Google

Non fa parte del firmware TIM. Si scarica "Android TV Home" da APKMirror, **variante "Android 10+"** (la "12L+" non
funziona su Android 12): e' un file `.apkm`, cioe' uno zip da estrarre. **Prima di installarla verifica che sia
l'originale distribuito da Google Play** con `apksigner`, che fa parte degli Android build-tools
(`brew install --cask android-commandlinetools`, poi `sdkmanager "build-tools;35.0.0"`; serve Java,
`brew install openjdk`):

```bash
apksigner verify --verbose --print-certs base.apk
#  "Verified for SourceStamp: true"
#  Source Stamp Signer SHA-256: 3257d599a49d2c961a471ca9843f59d341a405884583fc087df4237b733bbd6d   (Google Play)
#  Signer #1: O=Google Inc.  SHA-256: d53185b68f049093851b761d124edc25ab3d179dc232e7575d45d020e5d6613e
adb install-multiple -r -i com.android.vending base.apk split_config.it.apk split_config.en.apk split_config.xhdpi.apk
bin/debloat.sh
```

Vale per il TIMVISION BOX e per ogni box dell'operatore senza Home Google. Il timbro del Play Store copre tutto il contenuto del file: una versione modificata non passerebbe la verifica.
`-i com.android.vending` la registra come installata dal Play Store, che poi la aggiorna da solo.

## Cosa non si puo' fare (e perche')

- **TV che non usano Android**: Samsung (Tizen), LG (webOS) e altri sistemi non hanno ADB ne' `pm`, quindi questi
  strumenti non funzionano. Le app di sistema non si possono togliere; si possono solo ridurre pubblicita' e
  raccolta dati dalle impostazioni privacy del TV.

Sul TIMVISION BOX:

- **Firmware pulito, Google TV vera o Linux**: il bootloader e' bloccato e l'avvio e' verificato. Il box accetta solo
  firmware firmati TIM/Sagemcom, e per questo modello non esiste un firmware alternativo.
- **Togliere il carosello in cima alla Home Google**: lo scarica la Home dai server Google, senza un interruttore.
- **Aggiornamenti di sicurezza del sistema**: solo TIM puo' fornirli (fermi ad aprile 2025) e la pulizia li blocca.
  Le app (WebView, servizi Google, streaming) continuano ad aggiornarsi dal Play Store.
- **Reset di fabbrica senza telecomando**: la configurazione iniziale TIM chiede di abbinare un telecomando
  Bluetooth. Serve un telecomando o una tastiera USB; poi si riattiva ADB e si rilancia la pulizia.

## Contribuire

Nuovi profili, correzioni e miglioramenti sono benvenuti: leggi [CONTRIBUTING.md](CONTRIBUTING.md). I profili sono
controllati dal motore prima di essere caricati (solo le variabili previste, nessun comando), ma vanno comunque
rivisti a mano prima di accettarli.

## Licenza e riconoscimenti

MIT, vedi [LICENSE](LICENSE).

- Il telecomando di rete usa [`androidtvremote2`](https://github.com/tronikos/androidtvremote2) di tronikos
  (Apache-2.0) come dipendenza; l'abbinamento col protocollo vecchio (`--v1`) segue la sua implementazione del
  calcolo del codice e della creazione del certificato.
- Gli elenchi dei pacchetti nei profili sono scritti da zero a partire da dispositivi reali, non derivati da altri
  progetti.
- Nessun file di terzi (APK, firmware, codice) e' incluso nella repo.
