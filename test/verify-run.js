// swarm verify: checks a project's replay log against tasqx, git and the artifacts on disk, using the dashboard's own
// derivation. Prints a JSON summary; exits 1 when it finds issues. Usage: node test/verify-run.js <project dir>
const fs = require('fs'), path = require('path'), vm = require('vm'), cp = require('child_process');
const dir = process.argv[2];
const page = fs.readFileSync(path.join(__dirname, '../dashboard.html'), 'utf8');
const ctx = {}; ctx.globalThis = ctx; vm.runInNewContext(page.split('<script>').find((s) => s.includes('swarm-derive.js')).split('</script>')[0], ctx);
const D = ctx.SwarmDerive;
const text = fs.readFileSync(path.join(dir, '.swarm/events.jsonl'), 'utf8');
const lines = text.split('\n').filter(Boolean);
const events = D.parseJsonl(text);
const tqFile = path.join(dir, '.swarm/tasqx.json');
const exp = fs.existsSync(tqFile) ? JSON.parse(fs.readFileSync(tqFile, 'utf8')) : [];
const tq = D.tasqxAdapter(exp);
const m = D.derive(events, tq);
const issues = [], ok = [];
const notes = [];
const bad = (s) => issues.push(s), good = (s) => ok.push(s);
if (lines.length !== events.length) bad(`${lines.length - events.length} malformed log lines`); else good(`all ${lines.length} log lines parse`);
// What the kit itself logs as the actor `swarm` (bin/swarm: the guard and your controls). A test keeps this list in step
// with every `swarm-log ... swarm <type>` call in bin/swarm.
const KIT = 'pause resume stop answer wake task_complete permit capacity hold throttle user_message gate orc_stop orc_fresh restart'.split(' ');
const KNOWN = [...new Set('accept reject project_start project_close phase hire release task_create assign reassign decision advice_request advice message review_assign test_assign task_complete escalate stall task_start delivered merged blocked review_pass review_fail test_pass test_fail waiting reply chat ask_closed'.split(' ').concat(KIT))];
const unknown = [...new Set(events.map((e) => e.type).filter((t) => !KNOWN.includes(t)))];
unknown.length ? bad('unknown event types: ' + unknown.join(', ')) : good('every event type is in the contract');
// Idempotency: one task_complete per task, one brief per task unless a reassign moves it (both since project_start).
const run0 = events.map((e) => e.type).lastIndexOf('project_start'), cur = events.slice(Math.max(run0, 0));
const dup = (type) => Object.entries(cur.filter((e) => e.type === type && e.task != null).reduce((n, e) => (n[e.task] = (n[e.task] || 0) + 1, n), {})).filter(([, k]) => k > 1);
const dupDone = dup('task_complete'), dupBrief = dup('assign');
dupDone.length ? bad('tasks completed more than once: ' + dupDone.map(([t, k]) => `#${t} (${k}x)`).join(', ')) : good('every task completed at most once');
dupBrief.length ? bad('tasks briefed more than once without a reassign: ' + dupBrief.map(([t, k]) => `#${t} (${k}x)`).join(', ')) : good('every task briefed once, or moved by reassign');
const roles = D.roles();
const kit = (e) => e.actor === 'swarm' && KIT.includes(e.type);
const badActors = [...new Set(events.filter((e) => !kit(e)).map((e) => e.actor).filter((a) => { const mm = /-([A-Z][A-Z0-9]*)-\d+$/.exec(a || ''); return !mm || !roles[mm[1]] || !a.startsWith(m.project.name + '-'); }))];
badActors.length ? bad('actors without prefix or roster code: ' + badActors.join(', ')) : good('every actor is <prefix>-<CODE>-NN with a roster code');
const missingData = events.filter((e) => ['hire', 'assign', 'review_assign', 'test_assign', 'task_create', 'message', 'decision'].includes(e.type) && (!e.data || !Object.keys(e.data).length)).map((e) => e.type + '#' + (e.task || '-'));
missingData.length ? bad('events without required data: ' + missingData.join(', ')) : good('every event that needs data has it');
const hires = events.filter((e) => e.type === 'hire');
const noModel = hires.filter((e) => !(e.data || {}).model).map((e) => e.data.session);
noModel.length ? bad('hires without model: ' + noModel.join(', ')) : good(`${hires.length} hires all carry model and effort`);
const tqTasks = (Array.isArray(exp) ? exp : exp.tasks || []);
const badIds = Object.keys(m.tasks).filter((k) => !/^\d+$/.test(k));
badIds.length ? bad('events with a malformed task id: ' + badIds.map((k) => JSON.stringify(k)).join(', ')) : good('every task id is a tasqx id');
const logIds = Object.keys(m.tasks).filter((k) => /^\d+$/.test(k)).map(Number), tqIds = tqTasks.map((t) => t.short_id);
const onlyLog = logIds.filter((i) => !tqIds.includes(i)), onlyTq = tqIds.filter((i) => !logIds.includes(i));
onlyLog.length ? bad('tasks in the log but not in tasqx: ' + onlyLog.join(', ')) : good('every log task is in tasqx');
onlyTq.length ? bad('tasqx tasks never logged: ' + onlyTq.join(', ')) : good('every tasqx task is in the log');
const noCreate = logIds.filter((i) => !m.tasks[i].created);
noCreate.length ? bad('tasks without task_create: ' + noCreate.join(', ')) : good('every task has a task_create');
for (const t of tqTasks) {
  const d = m.tasks[t.short_id]; if (!d) continue;
  if ((t.status === 'done') !== (d.lane === 'done')) bad(`#${t.short_id} tasqx ${t.status} but lane ${d.lane}/${d.sub}`);
  if (t.title !== d.title) bad(`#${t.short_id} title differs: log "${d.title}" tasqx "${t.title}"`);
  if ((t.checks || []).length !== d.checks.length) bad(`#${t.short_id} ${d.checks.length} checks in log, ${(t.checks || []).length} in tasqx`);
  const role = (t.tags || []).find((g) => /^role-/.test(g)); if (role && d.role && role !== d.role) bad(`#${t.short_id} role ${d.role} vs tasqx ${role}`);
  if (!tq[t.short_id].milestone && !d.milestone) bad(`#${t.short_id} has no milestone anywhere`);
  if (d.lane === 'done') {
    const stTq = (t.checks || []).map((c) => c.state), stLog = d.checks.map((c, i) => d.checkState[String(i + 1)]);
    const disagree = stLog.map((s, i) => s && stTq[i] && stTq[i] !== 'open' && ({ pass: 'passed', fail: 'failed' })[s] !== stTq[i] ? i + 1 : 0).filter(Boolean);
    if (stTq.length && stTq.every((x) => x === 'open')) bad(`#${t.short_id} done, but no check was ever set in tasqx`);
    if (disagree.length) bad(`#${t.short_id} check results differ log vs tasqx: ${disagree.join(',')}`);
    if (!d.mergedCommit && !d.commit && d.delivery && d.delivery.files.length) bad(`#${t.short_id} delivered files but has no commit`);
  }
}
good(`compared ${tqTasks.length} tasks field by field`);
const git = (a) => { try { return cp.execSync('git -C ' + JSON.stringify(dir) + ' ' + a, { stdio: ['ignore', 'pipe', 'ignore'] }).toString().trim() || 'ok'; } catch (e) { return null; } };
// The swarm's branch (bin/swarm int_branch): .swarm/branch, main for a project started before it existed.
const ib = (() => { try { return fs.readFileSync(path.join(dir, '.swarm/branch'), 'utf8').split('\n')[0].trim() || 'main'; } catch (e) { return 'main'; } })();
for (const t of Object.values(m.tasks)) {
  for (const c of [t.commit, t.mergedCommit].filter(Boolean)) {
    if (!git('cat-file -e ' + c + '^{commit}')) bad(`#${t.id} commit ${c} not in the repo`);
    else if (t.lane === 'done' && git('merge-base --is-ancestor ' + c + ' ' + ib) === null) bad(`#${t.id} commit ${c} not on ${ib}`);
  }
  for (const a of t.artifacts) if (!fs.existsSync(path.join(dir, '.swarm', a.path))) bad(`#${t.id} artifact missing on disk: ${a.path}`);
}
// A closed project leaves nothing behind: the guard removes merged worktrees and branches, so any left hold unmerged work.
if (m.project.closed && git('rev-parse --verify -q ' + ib)) {
  const left = (git("branch --format='%(refname:short)'") || '').split('\n').filter((b) => b.startsWith('task/'));
  const wts = (git('worktree list --porcelain') || '').split('\n').filter((l) => l.startsWith('worktree ')).length - 1;
  left.length || wts > 0 ? bad(`left after the close: ${left.length} task branches (${left.join(' ')}), ${Math.max(wts, 0)} extra worktrees`) : good('no task branch or worktree left after the close');
}
// A check that names no spec section, known-answer example or ruling drifts from the spec (a note, not an issue).
const unsourced = tqTasks.flatMap((t) => (t.checks || []).map((c) => [t.short_id, c.body || c.text || String(c)])).filter(([, b]) => !/\((SPEC|spec|§|K\d|DoD|ruling)[^)]*\)\s*$/.test(b.trim()));
if (unsourced.length) notes.push(`${unsourced.length} checks name no spec section, known-answer example or ruling: ` + [...new Set(unsourced.map(([i]) => '#' + i))].join(' '));
const arts = Object.values(m.tasks).reduce((n, t) => n + t.artifacts.length, 0);
good(`${arts} artifacts checked on disk`);
const lanes = {}; Object.values(m.tasks).forEach((t) => { lanes[t.lane] = (lanes[t.lane] || 0) + 1; });
console.log(JSON.stringify({ project: m.project.name, phase: m.project.phase, closed: !!m.project.closed, events: events.length, lanes, agents: Object.values(m.agents).map((a) => a.id + ':' + a.status + (a.model ? ':' + a.model : '')), openEscalations: m.escalations.filter((x) => !x.resolved).length, decisions: m.decisions.length, ok, issues, notes }, null, 1));
process.exitCode = issues.length ? 1 : 0;
