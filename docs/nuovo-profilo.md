# Creare un profilo per un nuovo dispositivo

Un profilo e' un file `profiles/<marca-modello>.conf` che dice al motore (`bin/debloat.sh`) **come riconoscere** il
dispositivo, **cosa togliere** e **cosa non toccare mai**. Prima di pubblicarlo va provato su un dispositivo vero.

## 1. Raccogli le informazioni

Con ADB attivo (vedi README):

```bash
bin/tv.sh status
adb -s "$TV_IP:5555" shell getprop ro.product.manufacturer      # per MATCH_MANUFACTURER
adb -s "$TV_IP:5555" shell getprop ro.product.model             # per MATCH_MODEL
adb -s "$TV_IP:5555" shell pm list packages -s | sort           # app di sistema
adb -s "$TV_IP:5555" shell pm list packages -3 | sort           # app installate (spesso preinstallate dall'operatore)
adb -s "$TV_IP:5555" shell cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.HOME
```

Per capire cosa fa un pacchetto: `adb shell dumpsys package <pacchetto> | grep -E "codePath|versionName|installer"`.
Le app in `/system/priv-app` sono parte del sistema; quelle in `/data/app` sono state installate dopo.

## 2. Scrivi il profilo

Parti da `profiles/timvision-dtiw3930.conf` come esempio. Regole:

- **`INCLUDE="android-tv-generic"`** per ereditare le voci prudenti valide per tutti.
- **Una voce per riga**: `"pacchetto | livello | descrizione in italiano"`.
  - `sicuro`: nessun effetto visibile (telemetria, promo, giochi preinstallati)
  - `consigliato`: toglie una funzione poco usata, o l'app dell'operatore
  - `avanzato`: ha conseguenze da conoscere (aggiornamenti di sistema, Home originale)
- **L'ordine conta**: metti per primi gli installatori dell'operatore, che altrimenti reinstallano il resto.
- **`PROTECT`**: espressioni regolari dei pacchetti che fanno funzionare l'hardware (driver video/audio, telecomando,
  LED, Wi-Fi). Il motore li salta anche se finiscono per errore in un elenco.
- Se togli la Home originale, imposta `HOME_ACTIVITY` (la nuova) e `RESTORE_HOME` (l'originale).
- `PROFILE_STATUS="da verificare"` finche' non hai completato il punto 3.

## 3. Prova sul dispositivo

```bash
bin/debloat.sh --profile <nome> --list       # il riconoscimento e le voci sono giusti?
bin/debloat.sh --profile <nome> --dry-run
bin/debloat.sh --profile <nome>              # applica
bin/debloat.sh --profile <nome> --verify     # riavvia: NIENTE deve ricomparire
```

Se qualcosa ricompare dopo il riavvio, c'e' un componente che lo reinstalla: cercalo nel log
(`adb shell dumpsys package <pacchetto> | grep installer` dice chi l'ha installato), toglilo **prima** degli altri
e riprova. Controlla anche che la Home, il telecomando e la riproduzione video funzionino.

Infine prova `--restore` e verifica che il dispositivo torni com'era.

## 4. Pubblica

- Imposta `PROFILE_STATUS="verificato"` e aggiungi in testa al file un commento con modello, versione Android,
  versione firmware (`getprop ro.build.display.id`) e le scoperte fatte.
- **Scrivi tu l'elenco**: non copiare elenchi da altri progetti con licenze diverse (per esempio GPL).
- Non includere numeri di serie, indirizzi MAC o IP, ne' file APK.
