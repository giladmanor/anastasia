"""Hebrew speech on macOS with the "say" command and the Carmit voice.

Excerpt. These functions and settings come from the earlier project, without change to the
logic. They are reference code, not app code.
"""

from __future__ import annotations

import re
import subprocess

# The default TTS settings of the earlier project.
DEFAULTS = {
    "tts": {"voice": "Carmit", "rate": 180, "speak": True},
}


def for_speech(text: str) -> str:
    """Prepare text for the Hebrew voice of "say".

    The transcription model writes ג'קט with an ASCII apostrophe. The Carmit voice then reads
    the UTF-8 bytes of a geresh aloud ("x d7 x b3"). With the Hebrew geresh (U+05F3) it reads
    ג׳, ז׳, and צ׳ correctly.
    """
    return re.sub(r"(?<=[א-ת])['’`׳]", "׳", text)


def voices() -> list[dict]:
    """The voices of "say" for Hebrew (he_IL)."""
    out = subprocess.run(["say", "-v", "?"], capture_output=True, text=True).stdout
    found = []
    for line in out.splitlines():
        m = re.match(r"^(.+?)\s+([a-z]{2}_[A-Z]{2})\s+#", line)
        if m and m.group(2) == "he_IL":
            found.append({"name": m.group(1).strip(), "locale": m.group(2)})
    return found


def say_sample(text: str, cfg: dict = DEFAULTS["tts"]) -> dict:
    """Speak the text with the voice and the rate of the settings. Do not wait for the end."""
    subprocess.Popen(["say", "-v", cfg["voice"], "-r", str(int(cfg["rate"])), for_speech(text)])
    return {"ok": True}
