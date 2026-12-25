# Agent Voice

Says which Claude Code session finished or needs you, using the session's name and a one-line summary. It stays quiet for the session you're already looking at. Windows only.

This is an early version. It has been lightly tested on one Windows 11 PC, but not thoroughly yet.

Run `/agent-voice:settings` to open the settings window, where you can pick a voice, download natural voices (157 MB from the sherpa-onnx project on GitHub) or add your own voice model. `/agent-voice:voice` changes the same settings in plain English.

For summaries, your request and the agent's reply are sent to Claude Haiku through your own Claude login. Turn this off with `/agent-voice:voice turn off AI summaries`. Speech is generated on your PC.

Full documentation is in the README at the root of this repository.
