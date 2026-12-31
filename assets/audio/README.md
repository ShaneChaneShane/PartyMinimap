# Alarm audio asset

`party_alarm.wav` is an original, procedurally synthesized five-second comedic
"boink-boing" alarm. It was generated for PartyMinimap by
`tool/generate_alarm_audio.py` using only sine-wave synthesis from the Python
standard library; it contains no samples, recordings, or third-party audio.
It is therefore not derived from any licensed work.

- Format: 16-bit PCM WAV, mono, 44.1 kHz
- Duration: 5.00 seconds
- Regenerate: `python tool/generate_alarm_audio.py`

The debug alarm test plays this asset with audioplayers. Phase 4 may reuse it
for separation alarms.
