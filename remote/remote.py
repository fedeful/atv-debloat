# /// script
# requires-python = ">=3.11"
# dependencies = ["androidtvremote2==0.3.3"]
# ///
"""Network remote for Android TV: works even WITHOUT ADB (e.g. right after a factory reset).

Uses the Android TV remote service, the same one used by the Google TV app on your phone.
Run it with uv, which installs the dependency by itself:

  uv run remote/remote.py pair              pairing: type the code shown on the TV
  uv run remote/remote.py status            on/off, foreground app
  uv run remote/remote.py key HOME DOWN OK  keys: HOME BACK OK UP DOWN LEFT RIGHT POWER VOL_UP VOL_DOWN MUTE
                                            SETTINGS PLAY or any KEYCODE name (e.g. MEDIA_STOP)
  uv run remote/remote.py url <link>        opens a link (e.g. https://www.youtube.com)

  --v1  use the old protocol (remote service not updated yet, e.g. a freshly reset box:
        4-character code instead of 6). Applies to pair and key.

Address: TV_IP variable or .tv.env file in the repo root.
Pairing certificate: ~/.config/androidtv-remote/ (ATV_CONFIG_DIR variable). Do not share it:
whoever has it can control the TV.
"""
from __future__ import annotations

import asyncio
import hashlib
import json
import os
import socket
import ssl
import struct
import sys
import time
from pathlib import Path

CLIENT_NAME = "androidtv-remote"
CONFIG_DIR = Path(os.environ.get("ATV_CONFIG_DIR", Path.home() / ".config" / "androidtv-remote"))
CERT, KEY = CONFIG_DIR / "cert.pem", CONFIG_DIR / "key.pem"
ALIASES = {"OK": "DPAD_CENTER", "ENTER": "DPAD_CENTER", "UP": "DPAD_UP", "DOWN": "DPAD_DOWN", "LEFT": "DPAD_LEFT",
           "RIGHT": "DPAD_RIGHT", "VOL_UP": "VOLUME_UP", "VOL_DOWN": "VOLUME_DOWN", "MUTE": "VOLUME_MUTE",
           "PLAY": "MEDIA_PLAY_PAUSE", "PAUSE": "MEDIA_PLAY_PAUSE"}
# Android key codes for the v1 protocol, which wants numbers.
V1_CODES = {"HOME": 3, "BACK": 4, "DPAD_UP": 19, "DPAD_DOWN": 20, "DPAD_LEFT": 21, "DPAD_RIGHT": 22,
            "DPAD_CENTER": 23, "VOLUME_UP": 24, "VOLUME_DOWN": 25, "POWER": 26, "MENU": 82,
            "MEDIA_PLAY_PAUSE": 85, "VOLUME_MUTE": 164, "SETTINGS": 176, "SLEEP": 223, "WAKEUP": 224}


def tv_ip() -> str:
    ip = os.environ.get("TV_IP")
    env = Path(__file__).resolve().parent.parent / ".tv.env"
    if not ip and env.exists():
        for line in env.read_text().splitlines():
            if line.strip().startswith("TV_IP="):
                ip = line.split("=", 1)[1].strip().strip("\"'")
    if not ip:
        sys.exit("Box address missing: set TV_IP=<ip> or create .tv.env (see README)")
    return ip


def key_name(k: str) -> str:
    k = k.upper().removeprefix("KEYCODE_")
    return ALIASES.get(k, k)


def tls_context() -> ssl.SSLContext:
    ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_CLIENT)
    ctx.check_hostname = False
    ctx.verify_mode = ssl.CERT_NONE  # the TV uses a self-signed certificate
    ctx.load_cert_chain(CERT, KEY)
    return ctx


# ---------------------------------------------------------------- current protocol (v2)

async def v2(cmd: str, args: list[str], host: str) -> None:
    from androidtvremote2 import AndroidTVRemote, CannotConnect, ConnectionClosed, InvalidAuth

    CONFIG_DIR.mkdir(parents=True, exist_ok=True, mode=0o700)
    remote = AndroidTVRemote(CLIENT_NAME, str(CERT), str(KEY), host)
    await remote.async_generate_cert_if_missing()

    if cmd == "pair":
        await remote.async_start_pairing()
        await remote.async_finish_pairing(input("Code shown on the TV (6 characters): ").strip().upper())
        print("Pairing complete")
        return

    try:
        await remote.async_connect()
    except InvalidAuth:
        sys.exit("Not paired: run 'pair' first")
    except (CannotConnect, ConnectionClosed) as e:
        sys.exit(f"Connection failed ({e}). If the box was just reset, try --v1")
    await asyncio.sleep(0.5)

    if cmd == "status":
        info = remote.device_info or {}
        print(f"box: {info.get('manufacturer')} {info.get('model')} ({host})")
        print(f"on:  {'yes' if remote.is_on else 'no'}")
        print(f"app: {remote.current_app}")
    elif cmd == "key":
        for k in args:
            remote.send_key_command(key_name(k))
            await asyncio.sleep(0.3)
    elif cmd == "url":
        remote.send_launch_app_command(args[0])
    await asyncio.sleep(0.5)
    remote.disconnect()


# ---------------------------------------------------------------- old protocol (v1)
# "Polo" pairing with JSON messages prefixed by a 4-byte length; binary commands on port 6466.
# The pairing code check (SHA-256 of modulus and exponent of both certificates + code) and the certificate
# creation follow the current-protocol implementation in androidtvremote2
# (https://github.com/tronikos/androidtvremote2, Copyright tronikos, Apache-2.0 license).

def _v1_send(sock: ssl.SSLSocket, mtype: int, payload: dict) -> None:
    msg = json.dumps({"protocol_version": 1, "status": 200, "type": mtype, "payload": payload}).encode()
    sock.sendall(struct.pack(">I", len(msg)) + msg)


def _v1_recv(sock: ssl.SSLSocket) -> dict:
    def exactly(n: int) -> bytes:
        data = b""
        while len(data) < n:
            chunk = sock.recv(n - len(data))
            if not chunk:
                sys.exit("Connection closed by the TV")
            data += chunk
        return data

    msg = json.loads(exactly(struct.unpack(">I", exactly(4))[0]))
    if msg.get("status") != 200:
        sys.exit(f"The TV refused: {msg}")
    return msg


def v1_pair(host: str) -> None:
    import base64

    from cryptography import x509
    from cryptography.hazmat.primitives import hashes, serialization
    from cryptography.hazmat.primitives.asymmetric import rsa

    CONFIG_DIR.mkdir(parents=True, exist_ok=True, mode=0o700)
    if not CERT.exists():  # same certificate format used by androidtvremote2
        import datetime

        key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
        name = x509.Name([x509.NameAttribute(x509.oid.NameOID.COMMON_NAME, CLIENT_NAME)])
        now = datetime.datetime.now(datetime.timezone.utc)
        cert = (x509.CertificateBuilder().subject_name(name).issuer_name(name).public_key(key.public_key())
                .serial_number(x509.random_serial_number()).not_valid_before(now)
                .not_valid_after(now + datetime.timedelta(days=3650)).sign(key, hashes.SHA256()))
        KEY.write_bytes(key.private_bytes(serialization.Encoding.PEM, serialization.PrivateFormat.TraditionalOpenSSL,
                                          serialization.NoEncryption()))
        CERT.write_bytes(cert.public_bytes(serialization.Encoding.PEM))
        KEY.chmod(0o600)

    sock = tls_context().wrap_socket(socket.create_connection((host, 6467), timeout=600))
    _v1_send(sock, 10, {"service_name": "AndroidTvRemote", "client_name": CLIENT_NAME})
    _v1_recv(sock)
    _v1_send(sock, 20, {"input_encodings": [{"type": 3, "symbol_length": 4}], "output_encodings": [],
                        "preferred_role": 1})
    options = _v1_recv(sock)
    encoding = (options.get("payload", {}).get("input_encodings") or [{"type": 3, "symbol_length": 4}])[0]
    _v1_send(sock, 30, {"encoding": encoding, "client_role": 1})
    _v1_recv(sock)

    pin = input(f"Code shown on the TV ({encoding['symbol_length']} characters): ").strip().upper()
    numbers = lambda c: (c.public_key().public_numbers().n, c.public_key().public_numbers().e)  # noqa: E731
    to_bytes = lambda n: n.to_bytes((n.bit_length() + 7) // 8, "big")  # noqa: E731
    cn, ce = numbers(x509.load_pem_x509_certificate(CERT.read_bytes()))
    sn, se = numbers(x509.load_der_x509_certificate(sock.getpeercert(True)))
    secret = hashlib.sha256(to_bytes(cn) + to_bytes(ce) + to_bytes(sn) + to_bytes(se) + bytes.fromhex(pin[2:])).digest()
    if secret[0] != int(pin[:2], 16):
        sys.exit("Invalid code: check it and try again")
    _v1_send(sock, 40, {"secret": base64.b64encode(secret).decode()})
    _v1_recv(sock)
    print("Pairing complete")


def v1_keys(host: str, keys: list[str]) -> None:
    sock = tls_context().wrap_socket(socket.create_connection((host, 6466), timeout=5))
    send = lambda t, p=b"": sock.sendall(struct.pack(">BBH", 1, t, len(p)) + p)  # noqa: E731

    def drain(seconds: float) -> None:
        sock.settimeout(seconds)
        try:
            while sock.recv(4096):
                pass
        except (socket.timeout, TimeoutError):
            pass

    name = CLIENT_NAME.encode()
    send(0, struct.pack(">IIBB", 1, 1, 32, 3) + b"\0" * 6 + bytes([len(name)]) + name)  # configuration
    drain(0.5)
    for k in keys:
        k = key_name(k)
        code = V1_CODES.get(k) or int(k)
        for action in (0, 1):  # pressed, released
            send(2, struct.pack(">QII", int(time.time() * 1000), action, code))
            time.sleep(0.05)
        drain(0.4)
    sock.close()


def main() -> None:
    args = [a for a in sys.argv[1:] if a != "--v1"]
    legacy = "--v1" in sys.argv
    if not args or args[0] not in {"pair", "status", "key", "url"} or (args[0] in {"key", "url"} and len(args) < 2):
        sys.exit(__doc__)
    cmd, rest, host = args[0], args[1:], tv_ip()
    if legacy:
        if cmd == "pair":
            v1_pair(host)
        elif cmd == "key":
            v1_keys(host, rest)
        else:
            sys.exit("With --v1 only 'pair' and 'key' are available")
    else:
        asyncio.run(v2(cmd, rest, host))


if __name__ == "__main__":
    main()
