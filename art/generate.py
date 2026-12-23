"""Малює постер гри через Nano Banana (Gemini API) і зберігає його в art/drafts.

Ключ береться зі змінної GEMINI_API_KEY (див. op.env для 1Password), ніде не друкується й не зберігається.
За взірець моделі дається старий постер, щоб фігури лишалися схожими на ті, що у грі.
  op run --env-file op.env -- py art/generate.py         два варіанти
  op run --env-file op.env -- py art/generate.py 1       один варіант
"""
import base64
import json
import os
import sys
import urllib.error
import urllib.request
from pathlib import Path

HERE = Path(__file__).parent
MODEL = "gemini-3-pro-image"
URL = f"https://generativelanguage.googleapis.com/v1/models/{MODEL}:generateContent"


def draw(prompt, reference):
    body = {
        "contents": [{"parts": [
            {"text": prompt},
            {"inline_data": {"mime_type": "image/png", "data": base64.b64encode(reference).decode()}},
        ]}],
        "generationConfig": {
            "responseModalities": ["TEXT", "IMAGE"],
            "imageConfig": {"aspectRatio": "16:9", "imageSize": "2K"},
        },
    }
    request = urllib.request.Request(URL, json.dumps(body).encode(), {
        "Content-Type": "application/json",
        "x-goog-api-key": os.environ["GEMINI_API_KEY"],
    })
    try:
        with urllib.request.urlopen(request, timeout=240) as response:
            answer = json.load(response)
    except urllib.error.HTTPError as error:
        sys.exit(f"Gemini refused: {error.code} {error.read().decode()[:600]}")
    for part in answer["candidates"][0].get("content", {}).get("parts", []):
        image = part.get("inlineData")
        if image:
            return image["mimeType"], base64.b64decode(image["data"])
    sys.exit(f"No picture in the answer: {json.dumps(answer)[:600]}")


def main():
    count = int(sys.argv[1]) if len(sys.argv) > 1 else 2
    prompt = (HERE / "poster-prompt.txt").read_text(encoding="utf-8")
    reference = (HERE / "reference.png").read_bytes()
    drafts = HERE / "drafts"
    drafts.mkdir(exist_ok=True)
    for i in range(1, count + 1):
        kind, data = draw(prompt, reference)
        file = drafts / f"poster-{i}{'.jpg' if 'jpeg' in kind else '.png'}"
        file.write_bytes(data)
        print(f"{file}: {len(data) // 1024} KB")


if __name__ == "__main__":
    main()
