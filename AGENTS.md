# AGENTS.md

Istruzioni per agenti AI che lavorano su questa repo.

## Cos'è

Strumenti per comandare dispositivi Android TV **senza telecomando fisico** e per ripulirli con **profili per
dispositivo**. Profilo di riferimento, verificato: TIMVISION BOX (Sagemcom DTIW3930, Android 12, firmware TIM con
bootloader bloccato). Documentazione e messaggi sono in **italiano**: mantieni la stessa lingua.

## Struttura

```
bin/_lib.sh                 funzioni comuni (TV_IP / .tv.env, connessione ADB, attesa avvio)
bin/tv.sh                   comando via ADB: tasti, app, link, testo, lettura/tocco dello schermo
bin/debloat.sh              motore di pulizia: applica un profilo (--list --dry-run --verify --restore --level)
profiles/*.conf             profili: riconoscimento, pacchetti da togliere (con livello), protetti, impostazioni
docs/nuovo-profilo.md       come creare e verificare un profilo
CONTRIBUTING.md             regole per contributi e PR (repo aperta a contributi)
.github/pull_request_template.md   lista di controlli per le PR
.github/workflows/check.yml        CI: sintassi, ShellCheck, --check dei profili, compilazione Python
remote/remote.py            telecomando di rete senza ADB (protocollo attuale e --v1), lanciato con uv
.claude/skills/tv-shell     skill: uso degli script shell
.claude/skills/tv-remote    skill: uso del telecomando di rete
```

## Comandi

```bash
bin/tv.sh status                       # primo controllo: il box risponde via ADB?
bin/debloat.sh --list                  # profilo riconosciuto e stato dei pacchetti
bin/debloat.sh --dry-run               # cosa farebbe la pulizia
uv run remote/remote.py status         # telecomando di rete
bash -n bin/*.sh                       # controllo sintassi
bin/debloat.sh --check                 # controllo dei profili, senza dispositivo (gira anche in CI)
uv run python -m py_compile remote/remote.py
```

Configurazione locale: `.tv.env` con `TV_IP=<ip>` (escluso da git). Certificati di abbinamento:
`~/.config/androidtv-remote/`.

## Convenzioni

- **Shell prima di tutto.** Tutto cio' che si puo' fare con `adb` va negli script in `bin/` (bash compatibile con la
  **3.2 di macOS**: niente `${var^^}`, array associativi, `mapfile`). Python solo dove serve davvero (protocollo
  telecomando con TLS e protobuf).
- **Niente venv ne' requirements.** Le dipendenze Python sono dichiarate nello script (blocco `# /// script`,
  PEP 723) e si lancia con `uv run`. Una sola dipendenza: `androidtvremote2`.
- Niente IP, MAC, email o altri dati personali nel codice o nella documentazione: l'indirizzo arriva da `TV_IP`.
- Ogni modifica che tocca il box va **provata sul box** e, se riguarda app o impostazioni, verificata **dopo un
  riavvio**.

## Regole di sicurezza (non negoziabili)

1. App di sistema: **solo** `pm uninstall --user 0` (reversibile con `cmd package install-existing`).
   **Mai** `pm disable-user`: il firmware TIM le riattiva a ogni avvio.
2. **L'ordine conta**: gli installatori dell'operatore vanno tolti per primi (sul TIMVISION BOX
   `com.sagemcom.ota.apkinstaller`), altrimenti reinstallano il resto. Il motore toglie le voci del profilo
   specifico prima di quelle del profilo incluso.
3. I componenti hardware vanno in `PROTECT` nel profilo (es. gli altri `com.sagemcom.*`, `com.broadcom.*`).
   Mai togliere `PROTECT` per far passare una voce.
4. **Mai** reset di fabbrica, `wipe`, `flash`, `fastboot`, sblocco del bootloader o exploit senza una richiesta
   esplicita dell'utente. Un reset riporta la configurazione iniziale TIM, che pretende un telecomando fisico.
5. **Mai** pubblicare o committare: certificati (`*.pem`), `.tv.env`, file APK/APKM (copyright di terzi).
6. APK installati a mano: verificare la firma con `apksigner verify --verbose --print-certs` prima di installarli.
   Per le app Google: "Verified for SourceStamp: true" con firmatario del timbro = Google Play
   (`3257d599…bd6d`, vedi README).
7. Per azioni che l'utente non puo' annullare facilmente (riavvii durante l'uso, installazioni, rimozioni) chiedi
   conferma, a meno che l'utente non l'abbia gia' chiesto esplicitamente.

## Profili

- Un profilo nuovo nasce con `PROFILE_STATUS="da verificare"` e diventa `verificato` solo dopo `--verify`
  (riavvio, niente ricompare) e `--restore` provati su un dispositivo vero. Procedura: `docs/nuovo-profilo.md`.
- Elenchi scritti da noi: **non copiare** elenchi da altri progetti con licenze diverse (es. UAD-ng, GPL-3.0).
- I file `.conf` vengono eseguiti da bash: devono contenere **solo assegnazioni di variabili**. `check_profile` in
  `bin/debloat.sh` lo verifica prima di caricarli (variabili ammesse, niente espansioni): non indebolirlo. Rivedi ogni profilo
  proposto da altri prima di accettarlo: un comando nascosto lì dentro verrebbe eseguito sul computer di chi lo usa.

## Cose gia' verificate (non rifarle da capo)

- Il bootloader e' bloccato (`ro.boot.flash.locked=1`, avvio verificato `green`): niente firmware alternativi.
  Per questo modello non esistono firmware Android TV "puliti".
- La Google TV vera non si puo' installare; la **Home Android TV** di Google (`com.google.android.tvlauncher`,
  variante "Android 10+") si', con `-i com.android.vending` perche' il Play Store la aggiorni.
- Il carosello in cima alla Home Google arriva dai server Google: non si disattiva senza root.
- Il servizio telecomando del box appena resettato usa il protocollo vecchio (v1, JSON); si aggiorna da solo al v2.
- Samsung (Tizen) e LG (webOS) non sono Android: fuori dallo scopo di questa repo.
