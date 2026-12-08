#!/usr/bin/env python3
"""Revoke the development certificates that earlier CI builds created.

Each GitHub Actions run signs on a fresh Mac, so Xcode's automatic signing creates a new
"Apple Development" certificate through the App Store Connect API every time. Apple allows
only a few, and once they are used up the archive step fails with
"Your account has reached the maximum number of certificates".

This revokes only development certificates whose name says "Created via API" (the ones CI
made), never distribution certificates and never ones made in Xcode on a Mac. Revoking them
does not affect TestFlight or App Store builds, which are signed for distribution.

Needs only the standard library and the openssl command (both on GitHub's macOS runners).
Reads ASC_KEY_ID, ASC_ISSUER_ID and ASC_KEY_PATH from the environment.
Never fails the build: problems are printed as warnings.
"""

import base64
import json
import os
import subprocess
import sys
import time
import urllib.error
import urllib.request

API = "https://api.appstoreconnect.apple.com/v1"


def b64url(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode()


def der_to_raw(sig: bytes) -> bytes:
    """openssl writes ECDSA signatures as DER; JWT ES256 wants r and s as 32 bytes each."""
    if sig[0] != 0x30:
        raise ValueError("not a DER sequence")
    i = 2 if sig[1] < 0x80 else 2 + (sig[1] & 0x7F)
    parts = []
    for _ in range(2):
        if sig[i] != 0x02:
            raise ValueError("not a DER integer")
        length = sig[i + 1]
        value = sig[i + 2 : i + 2 + length].lstrip(b"\x00")
        parts.append(value.rjust(32, b"\x00"))
        i += 2 + length
    return parts[0] + parts[1]


def token(key_id: str, issuer: str, key_path: str) -> str:
    header = {"alg": "ES256", "kid": key_id, "typ": "JWT"}
    now = int(time.time())
    payload = {"iss": issuer, "iat": now, "exp": now + 600, "aud": "appstoreconnect-v1"}
    signing_input = f"{b64url(json.dumps(header).encode())}.{b64url(json.dumps(payload).encode())}"
    der = subprocess.run(
        ["openssl", "dgst", "-sha256", "-sign", key_path],
        input=signing_input.encode(),
        capture_output=True,
        check=True,
    ).stdout
    return f"{signing_input}.{b64url(der_to_raw(der))}"


def call(method: str, url: str, jwt: str):
    request = urllib.request.Request(url, method=method, headers={"Authorization": f"Bearer {jwt}"})
    with urllib.request.urlopen(request, timeout=30) as response:
        body = response.read()
        return json.loads(body) if body else None


def main() -> int:
    key_id = os.environ.get("ASC_KEY_ID", "")
    issuer = os.environ.get("ASC_ISSUER_ID", "")
    key_path = os.environ.get("ASC_KEY_PATH", "")
    if not (key_id and issuer and key_path and os.path.exists(key_path)):
        print("::warning::App Store Connect key not available; not checking certificates")
        return 0
    try:
        jwt = token(key_id, issuer, key_path)
        found = call("GET", f"{API}/certificates?filter[certificateType]=DEVELOPMENT,IOS_DEVELOPMENT&limit=200", jwt)
    except Exception as error:  # noqa: BLE001 - never fail the build here
        print(f"::warning::Could not list certificates: {error}")
        return 0

    made_by_ci = []
    for cert in found.get("data", []):
        attrs = cert.get("attributes", {})
        label = f"{attrs.get('name', '')} {attrs.get('displayName', '')}"
        if "Created via API" in label:
            made_by_ci.append((cert["id"], label.strip(), attrs.get("expirationDate", "")))

    print(f"Development certificates: {len(found.get('data', []))}, made by CI: {len(made_by_ci)}")
    for cert_id, label, expires in made_by_ci:
        try:
            call("DELETE", f"{API}/certificates/{cert_id}", jwt)
            print(f"Revoked {label} (expires {expires})")
        except urllib.error.HTTPError as error:
            print(f"::warning::Could not revoke {label}: HTTP {error.code}. "
                  "The API key may need the Admin role; revoke it by hand under Certificates.")
        except Exception as error:  # noqa: BLE001
            print(f"::warning::Could not revoke {label}: {error}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
