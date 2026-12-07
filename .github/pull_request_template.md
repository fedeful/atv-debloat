## Cosa cambia

<!-- Breve descrizione. Per un nuovo profilo: marca, modello, versione Android e firmware (ro.build.display.id). -->

## Controlli

- [ ] Ho letto [CONTRIBUTING.md](../CONTRIBUTING.md)
- [ ] `bash -n bin/*.sh`, `bin/debloat.sh --check` e `uv run python -m py_compile remote/remote.py` senza errori
- [ ] Nessun dato personale (seriali, MAC, IP, email) e nessun file APK/firmware

### Solo per profili nuovi o modificati

- [ ] Il file `.conf` contiene **solo assegnazioni di variabili**
- [ ] Elenco scritto da me, non copiato da progetti con altre licenze
- [ ] Componenti hardware in `PROTECT`
- [ ] Provato su un dispositivo vero: `--dry-run`, applicazione, `--verify` (niente ricompare), `--restore`
- [ ] Se non ho potuto provare tutto: `PROFILE_STATUS="da verificare"`

<details><summary>Output di <code>bin/debloat.sh --list</code> e <code>--verify</code></summary>

```
incolla qui
```

</details>
