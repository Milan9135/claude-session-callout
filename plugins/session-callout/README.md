# Session Callout

Says which Claude Code session needs you and why, using the session's name and one short sentence. It can also announce finished work. It stays quiet for the session you're already looking at. Windows only.

This is an early version. It has been lightly tested on one Windows 11 PC, but not thoroughly yet.

Run `/session-callout:settings` to open the settings window, where you can pick a voice, download natural voices (157 MB from the sherpa-onnx project on GitHub) or add your own voice model. `/session-callout:voice` changes the same settings in plain English.

For summaries, your request and the agent's reply are sent to Claude Haiku through your own Claude login. Turn this off with `/session-callout:voice turn off AI summaries`. Speech is generated on your PC.

Full documentation is in the README at the root of this repository.
