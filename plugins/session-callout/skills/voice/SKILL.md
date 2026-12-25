---
name: voice
description: Change or troubleshoot the session-callout plugin's spoken announcements - mute, unmute, pick a voice, speed, volume, install the natural voices, AI summaries, quiet rules, or why it did or didn't speak.
argument-hint: "[status | mute | unmute | install | voice emma | slower | volume 60 | ...]"
---

The user's request: $ARGUMENTS

Settings are in `${CLAUDE_PLUGIN_DATA}/config.json`. It holds only what the user has changed and may not exist yet. Defaults are in `${CLAUDE_PLUGIN_ROOT}/config.json`; never edit that file, because updates replace it.

To change something, read the user's file if it exists, set only the requested keys, and write it back as valid JSON. Changes apply from the next announcement, with no restart.

| Key | Meaning |
|---|---|
| `muted` | `true` silences everything |
| `announceDone` | `true` also announces finished work. By default it only speaks when the user is needed |
| `voice` | `kokoro:<name>`, `windows:<exact voice name>` or `model:<folder path>` |
| `customModels` | List of the user's own model folders, shown in the settings window |
| `speed` | 0.5 to 2.0, where 1.0 is normal |
| `volume` | 0 to 100 |
| `aiSummary` | `true` has Claude Haiku write the line, using a little of the user's Claude plan |
| `maxCharacters` | Length limit when no AI summary is used |
| `quietWhenViewing` | `true` stays silent for the session on screen |
| `awayMinutes` | Minutes without mouse or keyboard input before it speaks anyway |

If Kokoro isn't installed (no `${CLAUDE_PLUGIN_DATA}/kokoro` folder), `kokoro:` and `model:` voices fall back to a Windows voice.

Kokoro voices:
- British: george, daniel, fable, lewis, emma, alice, isabella, lily
- American: heart, bella, nicole, sarah, nova, sky, alloy, aoede, jessica, kore, river, michael, adam, echo, eric, fenrir, liam, onyx, puck

To install the natural voices, first tell the user it downloads about 157 MB from the sherpa-onnx project on GitHub, and get a yes unless they already agreed to that. Then run:

    powershell.exe -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_PLUGIN_ROOT}/scripts/install-kokoro.ps1" -DataDir "${CLAUDE_PLUGIN_DATA}"

List installed Windows voices with this PowerShell command:

    Add-Type -AssemblyName System.Speech; (New-Object System.Speech.Synthesis.SpeechSynthesizer).GetInstalledVoices().VoiceInfo.Name

With no request, or for `status`, show the current values (defaults plus the user's changes) and whether Kokoro is installed.

To find out why it spoke, read `spoken.log` in the data folder: the last 50 announcements with the event that triggered each. Failures are in `error.log` there.

Reply in one or two sentences.
