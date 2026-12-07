# Contribuire

Il progetto e' **aperto a modifiche e pull request**: nuovi profili per altri dispositivi, correzioni, miglioramenti
agli script e alla documentazione. Documentazione e messaggi sono in italiano; per le issue va bene anche l'inglese.

## Cosa e' utile

- **Profili per nuovi dispositivi** (box degli operatori, TV Android di Sony, Philips, TCL, Hisense, Xiaomi...):
  e' il contributo piu' prezioso. Procedura completa in [docs/nuovo-profilo.md](docs/nuovo-profilo.md).
- **Correzioni a profili esistenti**: un pacchetto che ricompare, una voce che rompe qualcosa, un aggiornamento del
  firmware che cambia i nomi dei pacchetti.
- **Script e documentazione**: bug, compatibilita' Linux, chiarimenti.

Per modifiche grandi (nuovi comandi, cambi di struttura) apri prima una issue per parlarne.

## Regole per i profili

1. **Provato su un dispositivo vero.** Un profilo `verificato` richiede `--dry-run`, applicazione, `--verify`
   (riavvio, niente ricompare) e `--restore`. Se non hai potuto provarlo tutto, usa `PROFILE_STATUS="da verificare"`.
2. **Elenchi scritti da te.** Non copiare elenchi da altri progetti con licenze diverse (es. UAD-ng e' GPL-3.0,
   incompatibile con la licenza MIT di questa repo).
3. **Solo assegnazioni di variabili.** I file `.conf` vengono eseguiti da bash: nessun comando, sostituzione
   (`$(...)`, backtick) o `source`. Il motore li controlla e rifiuta i profili non conformi, ma la revisione a mano
   resta obbligatoria.
4. **Hardware in `PROTECT`.** I pacchetti che fanno funzionare il dispositivo (driver, telecomando, video, audio,
   Wi-Fi) vanno protetti.
5. **Livelli onesti.** `sicuro` solo se non ha effetti visibili; aggiornamenti di sistema, Home originale e servizi
   di sicurezza sono almeno `avanzato`.
6. **Niente dati personali o file di terzi**: numeri di serie, MAC, IP, email, file APK/firmware.

## Regole per il codice

- **Shell prima di tutto**: tutto cio' che si fa con `adb` va negli script `bin/`, compatibili con la bash 3.2 di
  macOS (niente `${var^^}`, `mapfile`, array associativi).
- **Python solo se indispensabile**, con le dipendenze dichiarate nello script (PEP 723) e lanciato con `uv run`.
- Niente app di terzi da installare sul dispositivo.
- Prima della PR: `bash -n bin/*.sh`, `bin/debloat.sh --check` e `uv run python -m py_compile remote/remote.py`
  (gli stessi controlli girano in automatico su GitHub); se hai un dispositivo, prova i comandi toccati.

## Sicurezza

Se trovi un problema di sicurezza (per esempio un modo di far eseguire comandi tramite un profilo), **non aprire una
issue pubblica**: usa la segnalazione privata di GitHub (*Security → Report a vulnerability*).

## Licenza

Inviando un contributo accetti che venga distribuito con la licenza MIT del progetto.
