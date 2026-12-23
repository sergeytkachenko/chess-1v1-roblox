import argparse
import array
import hashlib
import json
import math
import os
import re
import subprocess
import sys
import time
import urllib.error
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PHRASES = ROOT / "src/shared/Phrases.lua"
TABLE = ROOT / "src/shared/CoachVoice.lua"
OUTPUT = ROOT / "sounds/lesson"
CACHE = Path(os.environ.get("COACH_CACHE", Path.home() / ".cache/chess-coach-voice"))
SETUP = json.loads((ROOT / "sounds/lesson.json").read_text(encoding="utf-8"))
RATE = SETUP["rate"]

LEAD, GAP, MARGIN = 0.1, 0.5, 0.04
FILE_SECONDS = 400
LOUDNESS, PEAK = 0.11, 0.89
FLOOR = 0.012


def read_phrases():
    source = PHRASES.read_text(encoding="utf-8")
    lines = source[source.index("Phrases.LINES = {") :]
    result = {}
    for language in re.finditer(r"^\t(\w+) = \{\n(.*?)^\t\},", lines, re.M | re.S):
        result[language[1]] = {
            topic[1]: re.findall(r'^\t\t\t"(.*)",$', topic[2], re.M)
            for topic in re.finditer(r"^\t\t(\w+) = \{\n(.*?)^\t\t\},", language[2], re.M | re.S)
        }
    return result


def acted(topic, index, text):
    moods = SETUP["moods"][topic]
    return f"[{moods[index % len(moods)]}] {text}"


def cached(language, text):
    key = json.dumps([SETUP["model_id"], RATE, SETUP["settings"], SETUP["voices"][language]["id"], text])
    return CACHE / (hashlib.sha256(key.encode()).hexdigest()[:24] + ".pcm")


def synthesize(language, text):
    path = cached(language, text)
    if path.exists():
        return 0
    voice = SETUP["voices"][language]["id"]
    request = urllib.request.Request(
        f"https://api.elevenlabs.io/v1/text-to-speech/{voice}?output_format=pcm_{RATE}",
        data=json.dumps(
            {
                "text": text,
                "model_id": SETUP["model_id"],
                "voice_settings": SETUP["settings"],
                "language_code": language,
            }
        ).encode(),
        headers={"xi-api-key": os.environ["ELEVENLABS_API_KEY"], "Content-Type": "application/json"},
    )
    for attempt in range(5):
        try:
            with urllib.request.urlopen(request, timeout=90) as response:
                data, cost = response.read(), int(response.headers.get("character-cost") or len(text))
            break
        except urllib.error.HTTPError as error:
            if error.code not in (429, 500, 502, 503) or attempt == 4:
                sys.exit(f"ElevenLabs answered {error.code}: {error.read().decode()[:300]}")
            time.sleep(2**attempt)
    path.parent.mkdir(parents=True, exist_ok=True)
    partial = path.with_suffix(".part")
    partial.write_bytes(data)
    partial.rename(path)
    return cost


def polish(raw):
    samples = array.array("h", raw)
    if sys.byteorder == "big":
        samples.byteswap()
    values = [sample / 32768 for sample in samples]
    window = RATE // 100
    levels = [
        math.sqrt(sum(value * value for value in values[start : start + window]) / window)
        for start in range(0, len(values), window)
    ]
    loud = [index for index, level in enumerate(levels) if level > FLOOR]
    if not loud:
        raise ValueError("silent line")
    margin = int(MARGIN * RATE)
    values = values[max(0, loud[0] * window - margin) : (loud[-1] + 1) * window + margin]
    speech = [level for level in levels if level > FLOOR]
    loudness = math.sqrt(sum(level * level for level in speech) / len(speech))
    gain = min(LOUDNESS / loudness, PEAK / max(abs(value) for value in values))
    fade = min(margin, len(values) // 4)
    for index in range(fade):
        values[index] *= index / fade
        values[-1 - index] *= index / fade
    return [value * gain for value in values]


def encode(samples, path):
    path.parent.mkdir(parents=True, exist_ok=True)
    data = array.array("h", (int(max(-1, min(1, value)) * 32767) for value in samples)).tobytes()
    command = ["ffmpeg", "-loglevel", "error", "-y", "-f", "s16le", "-ar", str(RATE), "-ac", "1", "-i", "-"]
    command += ["-map_metadata", "-1", "-fflags", "+bitexact", "-c:a", "libvorbis", "-q:a", "3", str(path)]
    subprocess.run(command, input=data, check=True)


def pack(phrases):
    table = []
    for language, topics in phrases.items():
        files, regions = [[0.0] * int(LEAD * RATE)], {}
        for topic, lines in topics.items():
            regions[topic] = []
            for index, text in enumerate(lines):
                text = acted(topic, index, text)
                line = polish(cached(language, text).read_bytes())
                if (len(files[-1]) + len(line)) / RATE > FILE_SECONDS:
                    files.append([0.0] * int(LEAD * RATE))
                start = len(files[-1]) / RATE
                files[-1] += line + [0.0] * int(GAP * RATE)
                regions[topic].append((len(files), start - 0.02, start + len(line) / RATE + 0.05))
        for old in OUTPUT.glob(f"{language}-*.ogg"):
            old.unlink()
        for number, samples in enumerate(files, 1):
            encode(samples, OUTPUT / f"{language}-{number}.ogg")
            print(f"{language}-{number}.ogg  {len(samples) / RATE:.1f} s")
        table.append((language, regions))
    rows = ["return {"]
    for language, regions in table:
        rows.append(f"\t{language} = {{")
        for topic, places in regions.items():
            rows.append(f"\t\t{topic} = {{")
            rows += [f"\t\t\t{{ {file}, {start:.2f}, {stop:.2f} }}," for file, start, stop in places]
            rows.append("\t\t},")
        rows.append("\t},")
    TABLE.write_text("\n".join(rows + ["}", ""]), encoding="utf-8")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--languages", default="en,uk,es")
    parser.add_argument("--topics")
    parser.add_argument("--variants", type=int, default=100)
    parser.add_argument("--no-pack", action="store_true")
    options = parser.parse_args()
    phrases = read_phrases()
    jobs = [
        (language, acted(topic, index, text))
        for language in options.languages.split(",")
        for topic, lines in phrases[language].items()
        if not options.topics or topic in options.topics.split(",")
        for index, text in enumerate(lines[: options.variants])
    ]
    with ThreadPoolExecutor(8) as pool:
        spent = sum(pool.map(lambda job: synthesize(*job), jobs))
    print(f"{len(jobs)} lines ready, {spent} characters spent")
    if not options.no_pack:
        pack(phrases)


if __name__ == "__main__":
    main()
