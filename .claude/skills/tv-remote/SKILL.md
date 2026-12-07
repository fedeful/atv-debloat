---
name: tv-remote
description: Telecomando di rete per Android TV (remote/remote.py, lanciato con uv) che funziona anche senza ADB. Usala per abbinare il Mac al box, accendere/spegnere, premere tasti, aprire link, sapere se il box e' acceso e quale app e' aperta, soprattutto quando il debug ADB non e' attivo (es. dopo un reset di fabbrica). Con ADB attivo preferisci la skill tv-shell, che puo' anche leggere lo schermo.
---

# Telecomando di rete (senza ADB)

Usa il servizio telecomando di Android TV (porte 6466/6467), lo stesso dell'app Google TV sul telefono.
Si lancia con `uv`, che installa da solo la dipendenza dichiarata nello script: **non creare venv o requirements**.

```bash
uv run remote/remote.py status
uv run remote/remote.py key HOME DOWN OK      # HOME BACK OK UP DOWN LEFT RIGHT POWER VOL_UP VOL_DOWN MUTE SETTINGS PLAY
uv run remote/remote.py url https://www.youtube.com
```

Indirizzo: `TV_IP` o file `.tv.env`. Box in rete: `dns-sd -B _androidtvremote2._tcp local.` (protocollo attuale)
e `dns-sd -B _androidtvremote._tcp local.` (protocollo vecchio).

## Abbinamento (serve una volta, o dopo un reset del box)

L'abbinamento chiede un codice che compare **sullo schermo del TV**: l'utente deve leggerlo e dirtelo.
`pair` legge il codice da tastiera, quindi in una sessione non interattiva passalo così:

```bash
echo "<CODICE>" | uv run remote/remote.py pair         # codice di 6 caratteri
echo "<CODICE>" | uv run remote/remote.py pair --v1    # protocollo vecchio: codice di 4 caratteri
```

Il codice va chiesto all'utente **dopo** aver avviato l'abbinamento: lancialo in background, chiedi il codice e
passalo al processo, oppure avvia `pair` quando l'utente ha gia' il codice davanti (il codice scade se si riavvia
l'abbinamento).

## Quale protocollo

- Box appena resettato / prima configurazione: il servizio telecomando puo' essere ancora quello **vecchio**
  (mDNS `_androidtvremote._tcp`, codice di 4 caratteri) → usa `--v1` (solo `pair` e `key`).
- Dopo il primo aggiornamento dal Play Store passa da solo al protocollo **attuale** (`_androidtvremote2._tcp`,
  codice di 6 caratteri) → niente `--v1`.
- Se compare `certificate unknown`, il box ha dimenticato l'abbinamento (succede quando la configurazione iniziale
  riparte): rifai `pair`.

## Limiti da sapere

- **Non vede lo schermo.** Chiedi all'utente cosa compare, un passo alla volta, oppure attiva ADB e usa **tv-shell**.
- Durante la configurazione iniziale il box **blocca** il telecomando di rete mentre cerca il telecomando Bluetooth;
  il tasto BACK fa ripartire la configurazione e cancella l'abbinamento.
- Il certificato e' in `~/.config/androidtv-remote/` (`ATV_CONFIG_DIR` per cambiarlo): **mai** copiarlo nella repo
  o condividerlo, chi lo possiede comanda il TV.
