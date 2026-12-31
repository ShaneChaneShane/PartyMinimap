"""Generate PartyMinimap's original comedic alarm sound.

The asset is synthesized from sine waves with no samples or third-party audio.
Run from the repository root with:

    python tool/generate_alarm_audio.py

It writes assets/audio/party_alarm.wav (16-bit mono PCM, 44.1 kHz, 5 seconds).
"""

from __future__ import annotations

import math
import struct
import wave
from pathlib import Path

SAMPLE_RATE = 44100
DURATION_SECONDS = 5.0
OUTPUT = Path(__file__).resolve().parent.parent / "assets" / "audio" / "party_alarm.wav"


def envelope(t: float, duration: float, attack: float = 0.008, release: float = 0.03) -> float:
    if t < attack:
        return t / attack
    if duration - t < release:
        return max(0.0, (duration - t) / release)
    return 1.0


def add_tone(
    buffer: list[float],
    *,
    start: float,
    duration: float,
    start_hz: float,
    end_hz: float,
    amplitude: float,
    vibrato_hz: float = 0.0,
    vibrato_depth: float = 0.0,
    decay: float = 0.0,
) -> None:
    first = int(start * SAMPLE_RATE)
    count = int(duration * SAMPLE_RATE)
    phase = 0.0
    for index in range(count):
        local = index / SAMPLE_RATE
        fraction = local / duration
        frequency = start_hz + (end_hz - start_hz) * fraction
        if vibrato_hz:
            frequency *= 1.0 + vibrato_depth * math.sin(
                2.0 * math.pi * vibrato_hz * local
            )
        phase += 2.0 * math.pi * frequency / SAMPLE_RATE
        env = envelope(local, duration)
        if decay:
            env *= math.exp(-decay * local)
        # A little second harmonic gives the "boing" a toy-like timbre.
        sample = math.sin(phase) + 0.18 * math.sin(2.0 * phase)
        destination = first + index
        if destination < len(buffer):
            buffer[destination] += amplitude * env * sample


def main() -> None:
    total_samples = int(DURATION_SECONDS * SAMPLE_RATE)
    buffer = [0.0] * total_samples

    # Five "boink-boing" events followed by a wobbling sign-off. Every event
    # starts and ends with a short silent gap so the pulses stay comedic.
    events = [
        (0.00, 260.0, 820.0, 820.0, 220.0),
        (0.86, 320.0, 980.0, 980.0, 180.0),
        (1.72, 220.0, 720.0, 720.0, 320.0),
        (2.58, 420.0, 1180.0, 1180.0, 210.0),
        (3.44, 270.0, 780.0, 780.0, 260.0),
    ]
    for start, rise_lo, rise_hi, fall_hi, fall_lo in events:
        add_tone(
            buffer,
            start=start,
            duration=0.20,
            start_hz=rise_lo,
            end_hz=rise_hi,
            amplitude=0.42,
            vibrato_hz=14.0,
            vibrato_depth=0.025,
        )
        add_tone(
            buffer,
            start=start + 0.21,
            duration=0.24,
            start_hz=fall_hi,
            end_hz=fall_lo,
            amplitude=0.50,
            vibrato_hz=26.0,
            vibrato_depth=0.10,
            decay=2.2,
        )

    add_tone(
        buffer,
        start=4.30,
        duration=0.58,
        start_hz=560.0,
        end_hz=120.0,
        amplitude=0.52,
        vibrato_hz=18.0,
        vibrato_depth=0.12,
        decay=1.2,
    )

    # Normalize gently to avoid clipping while leaving predictable output.
    peak = max(abs(value) for value in buffer) or 1.0
    scale = 0.72 / peak
    frames = b"".join(
        struct.pack("<h", int(max(-0.98, min(0.98, value * scale)) * 32767))
        for value in buffer
    )

    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUTPUT), "wb") as wav:
        wav.setnchannels(1)
        wav.setsampwidth(2)
        wav.setframerate(SAMPLE_RATE)
        wav.writeframes(frames)

    # Prime the pulse timing check: the vibration pattern in app_config.dart
    # sums to about the same duration as this asset.
    print(f"Wrote {OUTPUT} ({len(frames)} bytes, {DURATION_SECONDS:.2f} s)")


if __name__ == "__main__":
    main()
