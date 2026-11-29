"""Apply the death-audio fix to an installed Voice of the Mudcrab mod.

Usage: python scripts/patch_mudcrab_voice.py "<VoiceoftheMudcrab mod directory>"
Only actor.lua is changed; its original bytes are backed up beside the file.
"""

import argparse
from pathlib import Path


def patch(source: str) -> str:
    marker = "local function stopVoiceOnDeath()"
    if marker in source:
        return source
    changes = {
        "local function speak(category)\n": """-- Stop only this mod's voice, leaving animation death sounds intact.
local function stopVoiceOnDeath()
    if not types.Actor.isDead(self) then return false end
    if lastFile ~= '' then
        core.sound.stopSoundFile3d(lastFile, self)
        lastFile = ''
    end
    return true
end

local function speak(category)
    if stopVoiceOnDeath() then return end
""",
        "        onActive = setupAutomaticLines,": """        onActive = setupAutomaticLines,
        onUpdate = stopVoiceOnDeath,""",
    }
    for before, after in changes.items():
        if source.count(before) != 1:
            raise ValueError(f"Unsupported actor.lua; expected exactly one {before!r}")
        source = source.replace(before, after)
    return source


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mod_directory", type=Path)
    args = parser.parse_args()
    target = args.mod_directory / "scripts/VoiceoftheMudcrab/actor.lua"
    original = target.read_bytes()
    source = original.decode("utf-8").replace("\r\n", "\n")
    updated = patch(source)
    if updated == source:
        print(f"Already patched: {target}")
        return
    backup = target.with_suffix(".lua.before-death-audio-fix")
    if backup.exists() and backup.read_bytes() != original:
        raise ValueError(f"Refusing to overwrite a different backup: {backup}")
    backup.write_bytes(original)
    newline = "\r\n" if b"\r\n" in original else "\n"
    target.write_bytes(updated.replace("\n", newline).encode("utf-8"))
    print(f"Patched: {target}")


if __name__ == "__main__":
    main()
