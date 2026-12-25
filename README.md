# Session Callout

**Hear which Claude Code session needs you, and why.**

> [!NOTE]
> **Early version (0.1.0).** I started this project in December 2026. The main features work, and I've tried it out while building it and while working on other things, but it hasn't been thoroughly tested yet. See [Project status](#project-status) for details.

Running several coding agents at once means constantly checking which one is stuck waiting for you. Session Callout says it out loud, using the session's own name and one short sentence:

> "Shop checkout asks: Should coupons apply before or after tax?"
>
> "Shop checkout needs permission: Install packages."

## Features

- **Names the session**, so you know which agent is talking.
- **Only speaks when you're needed:** for a question, an approval, or something you have to do. It can announce finished work too, if you turn that on.
- **Summarizes** in one short sentence, instead of reading the whole reply.
- **Stays quiet when you're already looking** at that session in the Claude desktop app, unless you've stepped away from the PC.
- **Takes turns** when several sessions finish at once.
- **Ignores automatic approvals.** It only mentions a permission prompt that is still waiting for you.
- **Natural voices** with [Kokoro](https://huggingface.co/hexgrad/Kokoro-82M), running entirely on your PC. The built-in Windows voices work with no download.
- **A settings window**, so there are no commands to learn, and you can add your own voice model.

<img src="settings.png" width="460" alt="The settings window, with a voice menu, sample button, speed and volume sliders, and behavior options">

## Install

You need Windows and the [`claude` command](https://code.claude.com/docs/en/overview). The Claude desktop app alone doesn't add that command to your terminal. Then run:

```
claude plugin marketplace add Milan9135/claude-session-callout
claude plugin install session-callout@session-callout
```

Restart Claude Code. It works right away with a Windows voice.

For the natural voices, run `/session-callout:settings` in a session and choose **Download natural voices** (157 MB). They sound much better, but take several seconds longer to start speaking.

## Settings

Run `/session-callout:settings` to open the settings window.

You can also ask in plain English with `/session-callout:voice`, for example:

- `/session-callout:voice mute`
- `/session-callout:voice slower`
- `/session-callout:voice why did it just speak?`

Changes apply from the next announcement.

### Use your own voice model

In the settings window, choose **Add your own model** and pick the model's folder. It needs to be a Piper (VITS) or Kokoro voice in [sherpa-onnx format](https://k2-fsa.github.io/sherpa/onnx/tts/index.html): an `.onnx` file with a `tokens.txt` next to it. Ready-made ones are on the [sherpa-onnx releases page](https://github.com/k2-fsa/sherpa-onnx/releases/tag/tts-models).

The natural voices need to be downloaded first, because they include the speech engine. If a model fails, Session Callout uses a Windows voice and notes why in its log.

## How it works

```mermaid
flowchart LR
    A[Claude Code hook] --> B{Looking at<br/>this session?}
    B -- yes --> C[Stay silent]
    B -- no --> D[Summarize<br/>with Claude Haiku]
    D --> H{Do you need<br/>to do something?}
    H -- no --> C
    H -- yes --> E[Generate audio<br/>Kokoro or Windows]
    E --> F[Wait for<br/>your turn]
    F --> G[Speak]
```

Claude Code runs [`speak.ps1`](plugins/session-callout/scripts/speak.ps1) in the background on three [hook events](https://code.claude.com/docs/en/hooks):

| Event | Meaning |
|---|---|
| `Stop` | The agent ended its turn, so it may be waiting for you |
| `PreToolUse` for `AskUserQuestion` | The agent is asking a question |
| `Notification` for `permission_prompt` | An approval has been waiting for about six seconds |

### Design decisions

- **The permission trigger is `Notification`, not `PermissionRequest`.** It fires only once a prompt has gone unanswered for a few seconds, so approvals that resolve on their own stay silent.
- **"Are you looking at it?" compares window titles.** The Claude desktop app puts the session's name in its window title. The script compares that with the name in the session's transcript, and checks how long the mouse and keyboard have been idle.
- **A named mutex is the queue.** Each announcement is its own process, and Windows releases the lock if one crashes, so there is no background service to manage.
- **Every step has a fallback.** If Haiku is unavailable, it reads a sentence from the reply. If the natural voice is missing or fails, it uses the Windows voice. Errors go to a log and never interrupt Claude.
- **The speech engine stays on version 1.x.** In testing, version 2.0.4 skipped words missing from its dictionary, such as "renamed", and couldn't run the Piper model I tried.
- **Downloads are pinned.** The voice installer checks both files against fixed SHA-256 hashes before unpacking them.
- **Haiku decides whether you're needed.** Every turn ends with the same `Stop` event, whether the agent is asking something or just reporting. The model that writes the summary also labels it as one or the other. Without it, the script looks for a closing question.

## Privacy and cost

- Speech is generated on your PC.
- For the summary, your request and the agent's reply are sent to Claude Haiku through your own Claude login. This uses a little of your plan, and you can turn it off.
- The last 50 announcements are kept in a log on your PC.

## Project status

**Lightly tested so far**, on my Windows 11 PC, during development and while working on other things:

- Announcing finished work and questions in real Claude Code sessions, with Claude Haiku summaries
- Staying quiet for the session on screen in the Claude desktop app, using simulated events
- Two announcements at once taking turns
- Natural voices, Windows voices and a Piper model
- Downloading the natural voices, and the settings window
- Wording and silence rules, with automated tests

**Not tested yet:**

- A real approval prompt in the desktop app (only simulated ones)
- Windows 10, and other PCs
- Claude Code in an interactive terminal
- Split view in the desktop app

**Next steps:**

- Use it daily and fix what comes up
- Test the items above
- Make natural voices start sooner

Found a problem? Please [open an issue](https://github.com/Milan9135/claude-session-callout/issues).

## Limitations

- Windows only, and local sessions only. Cloud sessions can't reach your speakers.
- Natural voices take several seconds to generate, so announcements arrive a little after the agent finishes.
- The "already looking" check only recognizes the Claude desktop app, so in a terminal it's expected to always speak.
- In split view, probably only the focused session counts as the one you're looking at.

## Development

The tests need Node.js. They check the wording and the rules for staying silent, and make no sound:

```
node plugins/session-callout/tests/test.js
```

To try local changes in a session:

```
claude --plugin-dir plugins/session-callout
```

## Uninstall

```
claude plugin uninstall session-callout@session-callout
```

## Similar projects

Other tools also give coding agents a voice, and may suit you better:

- [kjw0716/agent-voice](https://github.com/kjw0716/agent-voice) speaks short fixed phrases for seven coding tools on Windows.
- [Yugendiran/agent-voice](https://github.com/Yugendiran/agent-voice) narrates Claude Code and Codex while they work, on Windows, macOS and Linux.
- [Herald](https://github.com/al3xjohnson/herald) reads a summary when Claude Code finishes, on Windows and macOS.

Session Callout focuses on running several sessions at once: it says which session is talking, and stays quiet for the one you're already looking at.

## Credits

Built with [Claude Code](https://code.claude.com/docs/en/overview).

Voices by [Kokoro-82M](https://huggingface.co/hexgrad/Kokoro-82M) (Apache 2.0), run with [sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx) (Apache 2.0). Neither is bundled here; the installer downloads them from their official releases.

This is an unofficial community project, not made or endorsed by Anthropic.

## License

[MIT](LICENSE)
