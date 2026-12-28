#!/usr/bin/env python3
"""Configures Godot .wav.import files under audio/ to use QOA compression
(compress/mode=2) and seamless looping (edit/loop_mode=1) for ambience, bgm,
and ux_pet_purr_loop.wav to keep Android APK well below 55 MB."""
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parent.parent
AUDIO_ROOT = ROOT / "audio"


def main() -> None:
    updated = 0
    looped = 0
    for imp in sorted(AUDIO_ROOT.rglob("*.wav.import")):
        text = imp.read_text(encoding="utf-8")
        rel = imp.relative_to(ROOT).as_posix()
        should_loop = (
            rel.startswith("audio/ambience/")
            or rel.startswith("audio/bgm/")
            or imp.name == "ux_pet_purr_loop.wav.import"
        )
        # Set compress/mode=2 (QOA — ~4-5x smaller than PCM16, fast decode on mobile!)
        if "compress/mode=" in text:
            text = re.sub(r"compress/mode=\d+", "compress/mode=2", text)
        else:
            text += "\ncompress/mode=2\n"

        # Set edit/loop_mode=1 for seamless loops, 0 for one-shots
        loop_val = "1" if should_loop else "0"
        if "edit/loop_mode=" in text:
            text = re.sub(r"edit/loop_mode=\d+", f"edit/loop_mode={loop_val}", text)
        if should_loop:
            looped += 1

        # Keep edit/loop_end=-1 so Godot loops the entire trimmed clip cleanly
        imp.write_text(text, encoding="utf-8")
        updated += 1

    print(f"Configured QOA (compress/mode=2) on {updated} .wav.import files ({looped} looped).")


if __name__ == "__main__":
    main()
