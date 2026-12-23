"""Доводить згенеровані звуки до ладу: py sounds/tidy.py

Прибирає тишу на початку (щоб звук не відставав від ходу) та в кінці, вирівнює гучність,
плавно гасить хвіст. Повторний запуск нічого не псує. Потрібна лише стандартна бібліотека.
"""
import array
import wave
from pathlib import Path

PEAK = 0.89 * 32767  # -1 дБ
QUIET = 0.02  # частка найгучнішого місця, нижче якої вважаємо тишею


def tidy(path):
    with wave.open(str(path)) as source:
        channels, rate = source.getnchannels(), source.getframerate()
        data = array.array("h", source.readframes(source.getnframes()))
    frames = [data[i:i + channels] for i in range(0, len(data), channels)]
    loudness = [max(map(abs, frame)) for frame in frames]
    peak = max(loudness)
    heard = [i for i, value in enumerate(loudness) if value > peak * QUIET]
    first = max(0, heard[0] - rate // 500)
    last = min(len(frames), heard[-1] + rate // 10)
    frames = frames[first:last]
    gain, fade = PEAK / peak, min(rate // 12, len(frames))
    result = array.array("h")
    for i, frame in enumerate(frames):
        volume = gain * min(1, (len(frames) - i) / fade)
        result.extend(round(value * volume) for value in frame)
    with wave.open(str(path), "wb") as target:
        target.setnchannels(channels)
        target.setsampwidth(2)
        target.setframerate(rate)
        target.writeframes(result.tobytes())
    print(f"{path.stem}: {len(frames) / rate:.2f} s")


for file in sorted(Path(__file__).parent.glob("*.wav")):
    tidy(file)
