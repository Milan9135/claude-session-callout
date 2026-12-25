---
name: settings
description: Open the session-callout settings window, where the user picks a voice, adds their own voice model, and changes speed, volume and behavior.
---

Run this PowerShell command exactly once. It opens a window on the user's PC and returns immediately:

    Start-Process powershell.exe -WindowStyle Hidden -ArgumentList '-NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_PLUGIN_ROOT}/scripts/settings.ps1" -DataDir "${CLAUDE_PLUGIN_DATA}"'

Then reply only: "The Session Callout settings window is open." If the command fails, say so and give the error.
