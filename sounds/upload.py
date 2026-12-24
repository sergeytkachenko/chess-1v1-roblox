import hashlib
import json
import os
import re
import sys
import time
import urllib.error
import urllib.request
import uuid
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from threading import Lock

ROOT = Path(__file__).resolve().parent.parent
VOICES = ROOT / "sounds/lesson"
UPLOADED = VOICES / "assets.json"
CONFIG = ROOT / "src/shared/Config.lua"
API = "https://apis.roblox.com"
CREATOR = "5583112150"
UNIVERSE = "10789375874"
LANGUAGES = ("en", "uk", "es")
PATIENCE = 600


class Refused(Exception):
    pass


def call(method, path, body=None, kind="application/json"):
    headers = {"x-api-key": os.environ["ROBLOX_ASSETS_KEY"]}
    if body is not None:
        headers["Content-Type"] = kind
    request = urllib.request.Request(API + path, data=body, headers=headers, method=method)
    for attempt in range(6):
        try:
            with urllib.request.urlopen(request, timeout=120) as response:
                return json.load(response)
        except urllib.error.HTTPError as error:
            if error.code != 429 or attempt == 5:
                raise Refused(f"Roblox answered {error.code} to {method} {path}: {error.read().decode()[:400]}")
            time.sleep(5 * 2**attempt)


def send(path):
    boundary = uuid.uuid4().hex
    asset = {
        "assetType": "Audio",
        "displayName": f"Chess coach {path.stem}",
        "description": "Voice of the chess coach",
        "creationContext": {"creator": {"userId": CREATOR}},
    }
    body = (
        f'--{boundary}\r\nContent-Disposition: form-data; name="request"\r\n\r\n{json.dumps(asset)}\r\n'
        f'--{boundary}\r\nContent-Disposition: form-data; name="fileContent"; filename="{path.name}"\r\n'
        "Content-Type: audio/ogg\r\n\r\n"
    ).encode()
    body += path.read_bytes() + f"\r\n--{boundary}--\r\n".encode()
    operation = call("POST", "/assets/v1/assets", body, f"multipart/form-data; boundary={boundary}")
    deadline = time.monotonic() + PATIENCE
    while not operation.get("done"):
        if time.monotonic() > deadline:
            sys.exit(f"{path.name}: Roblox is still processing {operation['path']}")
        time.sleep(3)
        operation = call("GET", "/assets/v1/" + operation["path"])
    if "error" in operation:
        sys.exit(f"{path.name}: Roblox refused the file: {operation['error'].get('message')}")
    return int(operation["response"]["assetId"])


def moderation(asset):
    return call("GET", f"/assets/v1/assets/{asset}").get("moderationResult", {}).get("moderationState", "unknown")


def main():
    uploaded = json.loads(UPLOADED.read_text()) if UPLOADED.exists() else {}
    files = {language: sorted(VOICES.glob(f"{language}-*.ogg")) for language in LANGUAGES}
    prints = {path: hashlib.sha256(path.read_bytes()).hexdigest() for paths in files.values() for path in paths}
    fresh = [path for path, digest in prints.items() if digest not in uploaded]

    saving = Lock()

    def publish(path):
        asset = send(path)
        with saving:
            uploaded[prints[path]] = asset
            UPLOADED.write_text(json.dumps(uploaded, indent="\t") + "\n")
            print(f"{path.name}  {asset}", flush=True)

    if fresh:
        publish(fresh[0])
        with ThreadPoolExecutor(3) as pool:
            list(pool.map(publish, fresh[1:]))

    ids = [uploaded[digest] for digest in prints.values()]
    grant = {
        "subjectType": "Universe",
        "subjectId": UNIVERSE,
        "action": "Use",
        "requests": [{"assetId": asset} for asset in ids],
    }
    config = CONFIG.read_text(encoding="utf-8")
    for language, paths in files.items():
        row = ", ".join(str(uploaded[prints[path]]) for path in paths)
        config, count = re.subn(rf"^(\t\t{language} = )\{{.*\}},$", rf"\g<1>{{ {row} }},", config, flags=re.M)
        if count != 1:
            sys.exit(f"Config.COACH_VOICES has no single row for {language}")
    CONFIG.write_text(config, encoding="utf-8")
    for asset in ids:
        print(f"{asset}  {moderation(asset)}", flush=True)
    answer = call("PATCH", "/asset-permissions-api/v1/assets/permissions", json.dumps(grant).encode())
    if answer.get("errors"):
        raise Refused(f"The game may not use some files: {answer['errors']}")
    print("The game may use every file")


if __name__ == "__main__":
    try:
        main()
    except Refused as problem:
        sys.exit(str(problem))
