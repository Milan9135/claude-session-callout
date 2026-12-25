# Agent Voice

**Hear which Claude Code session finished, and what it needs from you.**

Running several coding agents at once means constantly checking which one is done and which one is stuck on a question. Agent Voice says it out loud, using the session's own name and a one-line summary:

> "Shop checkout is done. The coupon discount now applies before tax."
>
> "Shop checkout asks: Should coupons apply before or after tax?"
>
> "Shop checkout needs permission: Install packages."

## Features

- **Names the session**, so you know which agent is talking.
- **Summarizes** the work or the question in one short sentence, instead of reading the whole reply.
- **Stays quiet when you're already looking** at that session in the Claude desktop app, unless you've stepped away from the PC.
- **Takes turns** when several sessions finish at once.
- **Ignores automatic approvals.** It only mentions a permission prompt that is still waiting for you.
- **Natural voices** with [Kokoro](https://huggingface.co/hexgrad/Kokoro-82M), running entirely on your PC. The built-in Windows voices work with no download.
- **A settings window**, so there are no commands to learn, and you can add your own voice model.

<img src="settings.png" width="460" alt="The settings window, with a voice menu, sample button, speed and volume sliders, and behavior options">

## Install

You need Windows 10 or 11 and [Claude Code](https://code.claude.com/docs/en/overview). Run these in a terminal:

```
claude plugin marketplace add Milan9135/agent-voice
claude plugin install agent-voice@agent-voice
```

Restart Claude Code. It works right away with a Windows voice.

For the natural voices, run `/agent-voice:settings` in a session and choose **Download natural voices** (157 MB). They sound much better, but take several seconds longer to start speaking.

## Settings

Run `/agent-voice:settings` to open the settings window.

You can also ask in plain English with `/agent-voice:voice`, for example:

- `/agent-voice:voice mute`
- `/agent-voice:voice slower`
- `/agent-voice:voice why did it just speak?`

Changes apply from the next announcement.

### Use your own voice model

In the settings window, choose **Add your own model** and pick the model's folder. It needs to be a Piper (VITS) or Kokoro voice in [sherpa-onnx format](https://k2-fsa.github.io/sherpa/onnx/tts/index.html): an `.onnx` file with a `tokens.txt` next to it. Ready-made ones are on the [sherpa-onnx releases page](https://github.com/k2-fsa/sherpa-onnx/releases/tag/tts-models).

The natural voices need to be downloaded first, because they include the speech engine. If a model fails, Agent Voice uses a Windows voice and notes why in its log.

## How it works

```mermaid
flowchart LR
    A[Claude Code hook] --> B{Looking at<br/>this session?}
    B -- yes --> C[Stay silent]
    B -- no --> D[Summarize<br/>with Claude Haiku]
    D --> E[Generate audio<br/>Kokoro or Windows]
    E --> F[Wait for<br/>your turn]
    F --> G[Speak]
```

Claude Code runs [`speak.ps1`](plugins/agent-voice/scripts/speak.ps1) in the background on three [hook events](https://code.claude.com/docs/en/hooks):

| Event | Meaning |
|---|---|
| `Stop` | The agent finished its turn |
| `PreToolUse` for `AskUserQuestion` | The agent is asking a question |
| `Notification` for `permission_prompt` | An approval has been waiting for about six seconds |

### Design decisions

- **The permission trigger is `Notification`, not `PermissionRequest`.** It fires only once a prompt has gone unanswered for a few seconds, so approvals that resolve on their own stay silent.
- **"Are you looking at it?" compares window titles.** The Claude desktop app puts the session's name in its window title. The script compares that with the name in the session's transcript, and checks how long the mouse and keyboard have been idle.
- **A named mutex is the queue.** Each announcement is its own process, and Windows releases the lock if one crashes, so there is no background service to manage.
- **Every step has a fallback.** If Haiku is unavailable, it reads a sentence from the reply. If the natural voice is missing or fails, it uses the Windows voice. Errors go to a log and never interrupt Claude.
- **The speech engine stays on version 1.x.** Testing showed that 2.0 skips words missing from its dictionary, such as "renamed", and can't run Piper models.
- **Downloads are pinned.** The voice installer checks both files against fixed SHA-256 hashes before unpacking them.

## Privacy and cost

- Speech is generated on your PC.
- For the summary, your request and the agent's reply are sent to Claude Haiku through your own Claude login. This uses a little of your plan, and you can turn it off.
- The last 50 announcements are kept in a log on your PC.

## Limitations

- Windows only, and local sessions only. Cloud sessions can't reach your speakers.
- Natural voices take several seconds to generate, so announcements arrive a little after the agent finishes.
- The "already looking" check works in the Claude desktop app. In a terminal, it always speaks.
- In split view, only the focused session counts as the one you're looking at.

## Development

The tests need Node.js. They check the wording and the rules for staying silent, and make no sound:

```
node plugins/agent-voice/tests/test.js
```

To try local changes in a session:

```
claude --plugin-dir plugins/agent-voice
```

## Uninstall

```
claude plugin uninstall agent-voice@agent-voice
```

## Credits

Voices by [Kokoro-82M](https://huggingface.co/hexgrad/Kokoro-82M) (Apache 2.0), run with [sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx) (Apache 2.0). Neither is bundled here; the installer downloads them from their official releases.

## License

[MIT](LICENSE)
