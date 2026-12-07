## What changes

<!-- Short description. For a new profile: brand, model, Android version and firmware (ro.build.display.id). -->

## Checks

- [ ] I read [CONTRIBUTING.md](../CONTRIBUTING.md)
- [ ] `bash -n bin/*.sh`, `bin/debloat.sh --check` and `uv run python -m py_compile remote/remote.py` pass
- [ ] No personal data (serial numbers, MAC, IP, email) and no APK/firmware files

### New or changed profiles only

- [ ] The `.conf` file contains **only variable assignments**
- [ ] The list is my own, not copied from projects with other licenses
- [ ] Hardware components are in `PROTECT`
- [ ] Tested on a real device: `--dry-run`, apply, `--verify` (nothing comes back), `--restore`
- [ ] If I could not test everything: `PROFILE_STATUS="unverified"`

<details><summary>Output of <code>bin/debloat.sh --list</code> and <code>--verify</code></summary>

```
paste here
```

</details>
