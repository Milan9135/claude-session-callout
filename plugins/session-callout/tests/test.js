// node test.js   checks the spoken sentences without making any sound
const { spawnSync } = require('child_process');
const assert = require('assert');
const fs = require('fs');
const os = require('os');
const path = require('path');

const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'session-callout-'));
const transcript = (name, ...rows) => {
  const p = path.join(dir, name);
  fs.writeFileSync(p, rows.map(r => JSON.stringify(r)).join('\n') + '\n');
  return p;
};
const user = text => ({ type: 'user', message: { role: 'user', content: text } });
const wrap = input => ({ type: 'assistant', message: { content: [{ type: 'tool_use', name: 'mcp__ccd_turn__wrap_up', input }] } });
const tool = (id, name, input) => ({ type: 'assistant', message: { content: [{ type: 'tool_use', id, name, input }] } });
const result = id => ({ type: 'user', message: { content: [{ type: 'tool_result', tool_use_id: id, content: 'ok' }] } });
const prompt = { hook_event_name: 'Notification', notification_type: 'permission_prompt', message: 'Claude needs your permission' };
const title = { type: 'custom-title', customTitle: 'Caf\u00e9 login-fix', sessionId: 'x' };

const say = hook => {
  const r = spawnSync('powershell.exe',
    ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', path.join(__dirname, '../scripts/speak.ps1'), '-DryRun', '-NoAi'],
    { input: JSON.stringify(hook), encoding: 'utf8', env: { ...process.env, CLAUDE_PLUGIN_DATA: dir } });
  assert.strictEqual(r.status, 0, r.stderr);
  return r.stdout.trim();
};

const named = transcript('named.jsonl', title, user('hi'));
const Stop = 'Stop';
const cases = [
  ['done, markdown stripped', { hook_event_name: Stop, transcript_path: named, last_assistant_message: '**Fixed** the [bug](http://x.y) in `app.js`.\n\nDetails here.' },
    'Caf\u00e9 login fix is done. Fixed the bug in app.js.'],
  ['closing question', { hook_event_name: Stop, transcript_path: named, last_assistant_message: 'All set.\n\nTests pass. Want me to **push** it?' },
    'Caf\u00e9 login fix asks: Want me to push it?'],
  ['wrap-up question', { hook_event_name: Stop, transcript_path: transcript('ask.jsonl', title, user('hi'), wrap({ ask: 'Install it now?', recap: 'Built.' })), last_assistant_message: 'x' },
    'Caf\u00e9 login fix asks: Install it now?'],
  ['wrap-up recap', { hook_event_name: Stop, transcript_path: transcript('recap.jsonl', title, user('hi'), wrap({ recap: 'Built.' })), last_assistant_message: 'x' },
    'Caf\u00e9 login fix is done. Built.'],
  ['old wrap-up ignored', { hook_event_name: Stop, transcript_path: transcript('old.jsonl', title, user('hi'), wrap({ ask: 'Old?' }), user('next')), last_assistant_message: 'New.' },
    'Caf\u00e9 login fix is done. New.'],
  ['AskUserQuestion', { hook_event_name: 'PreToolUse', tool_name: 'AskUserQuestion', transcript_path: named, tool_input: { questions: [{ question: 'Which database?' }] } },
    'Caf\u00e9 login fix asks: Which database?'],
  ['question without the lead-up', { hook_event_name: 'PreToolUse', tool_name: 'AskUserQuestion', transcript_path: named, tool_input: { questions: [{ question: 'I found two copies. Delete the old one?' }] } },
    'Caf\u00e9 login fix asks: Delete the old one?'],
  ['several questions', { hook_event_name: 'PreToolUse', tool_name: 'AskUserQuestion', transcript_path: named, tool_input: { questions: [{ question: 'Which color?' }, { question: 'Which font?' }] } },
    'Caf\u00e9 login fix has 2 questions. First: Which color?'],
  ['only first sentence', { hook_event_name: Stop, transcript_path: named, last_assistant_message: 'Fixed app.js for you. It was a typo. Tests pass.' },
    'Caf\u00e9 login fix is done. Fixed app.js for you.'],
  ['permission', { ...prompt, transcript_path: transcript('perm.jsonl', title, tool('1', 'Bash', { description: 'Old step' }), result('1'), tool('2', 'Bash', { description: 'Install packages' })) },
    'Caf\u00e9 login fix needs permission: Install packages'],
  ['no double question', { ...prompt, transcript_path: transcript('q.jsonl', title, tool('1', 'AskUserQuestion', {})) }, ''],
  ['auto-approved check is silent', { hook_event_name: 'PermissionRequest', tool_name: 'Bash', permission_mode: 'auto', transcript_path: named, tool_input: { description: 'x' } }, ''],
  ['idle notification is silent', { hook_event_name: 'Notification', notification_type: 'idle_prompt', transcript_path: named }, ''],
  ['subagent quiet', { hook_event_name: Stop, agent_id: 'a1', cwd: 'C:\\a', last_assistant_message: 'x' }, ''],
  ['agents still running', { hook_event_name: Stop, cwd: 'C:\\a', last_assistant_message: 'x', background_tasks: [{ type: 'subagent', status: 'running' }] }, ''],
  ['dev server does not silence it', { hook_event_name: Stop, cwd: 'C:\\a', last_assistant_message: 'Up.', background_tasks: [{ type: 'shell', status: 'running' }] }, 'a is done. Up.'],
];

const configure = settings => fs.writeFileSync(path.join(dir, 'config.json'), JSON.stringify(settings));
const [done, question, ask, recap] = cases.map(c => c[1]);

configure({ muted: true });
assert.strictEqual(say(question), '', 'the user config must be able to mute');
console.log('ok   muted: silent');

configure({});
assert.strictEqual(say(done), '', 'finished work must be silent by default');
assert.strictEqual(say(recap), '', 'a recap without a question must be silent by default');
assert.strictEqual(say(question), 'Caf\u00e9 login fix asks: Want me to push it?');
assert.strictEqual(say(ask), 'Caf\u00e9 login fix asks: Install it now?');
console.log('ok   default: speaks only when the user is needed');

configure({ announceDone: true });   // for the cases below

let failed = 0;
for (const [name, hook, want] of cases) {
  const got = say(hook);
  const ok = got === want;
  if (!ok) failed++;
  console.log(`${ok ? 'ok  ' : 'FAIL'} ${name}: ${JSON.stringify(got)}${ok ? '' : ' wanted ' + JSON.stringify(want)}`);
}
fs.rmSync(dir, { recursive: true });
process.exit(failed ? 1 : 0);
