// Run: node --test test/   (Node 18+, no dependencies)
// The derivation tests from the dashboard handoff, run against the copy embedded in dashboard.html, so the page and the
// rules cannot drift apart.
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('fs');
const path = require('path');
const vm = require('vm');
const page = fs.readFileSync(path.join(__dirname, '../dashboard.html'), 'utf8');
const block = page.split('<script>').find((s) => s.includes('swarm-derive.js')).split('</script>')[0];
const ctx = { globalThis: {} }; ctx.globalThis = ctx; vm.runInNewContext(block, ctx);
const D = ctx.SwarmDerive;
const fx = (f) => fs.readFileSync(path.join(__dirname, 'fixtures', f), 'utf8');

test('real log (events.real.jsonl): every task done, both workers released, project closed', () => {
  const m = D.derive(D.parseJsonl(fx('events.real.jsonl')));
  assert.equal(m.project.name, 'domain-check');
  assert.ok(m.project.closed, 'project_close after the last phase');
  assert.deepEqual(Object.keys(m.tasks).sort(), ['1345', '1346', '1347', '1348', '1349']);
  for (const t of Object.values(m.tasks)) assert.equal(t.lane, 'done', '#' + t.id);
  assert.equal(m.agents['DEV-01'].status, 'released');
  assert.equal(m.agents['DEV-01'].hires, 2, 're-hire counted');
  assert.equal(m.agents['ORC-01'].full, 'domain-check-ORC-01', 'unprefixed actor normalised');
  assert.equal(m.tasks[1349].decisions.length, 4);
  assert.equal(m.tasks[1345].checkState['7'], 'pass');
  assert.ok(m.tasks[1349].findings.some((f) => f.sev === 'minor'), 'string findings parsed');
});

test('demo log: lanes and sub-states', () => {
  const m = D.derive(D.parseJsonl(fx('events.demo.jsonl')));
  const lane = (id) => [m.tasks[id].lane, m.tasks[id].sub].join('/');
  assert.equal(lane(1350), 'test/testing');
  assert.equal(lane(1351), 'test/awaiting_tester');
  assert.equal(lane(1353), 'test/awaiting_merge');
  assert.equal(lane(1352), 'test/merged');
  assert.equal(lane(1348), 'review/reviewing');
  assert.equal(lane(1355), 'doing/rework');
  assert.equal(lane(1358), 'doing/needs_ruling');
  assert.equal(lane(1360), 'doing/assigned');
  assert.equal(lane(1341), 'done/done');
  assert.equal(lane(1347), 'backlog/open');
  assert.equal(m.tasks[1355].reviewFails, 2);
  assert.equal(m.tasks[1355].dev, 'DEV-02', 'reassign moves the builder');
  assert.ok(m.tasks[1357].stalled, 'stall event marks the task');
  assert.equal(m.tasks[1350].milestone, 'm2');
});

test('demo log: agents, escalations, advice, artifacts', () => {
  const m = D.derive(D.parseJsonl(fx('events.demo.jsonl')));
  assert.equal(m.agents['DEV-02'].model, 'opus');
  assert.equal(m.agents['DAT-01'].status, 'blocked');
  assert.equal(m.agents['TST-01'].status, 'testing');
  assert.equal(m.agents['PRF-01'].status, 'advising', 'open advice_request');
  assert.equal(m.agents['PRD-01'].status, 'released');
  assert.equal(m.escalations.length, 2);
  assert.ok(m.escalations[0].resolved, 'esc-1 resolved by decision.resolves');
  assert.equal(m.escalations[1].resolved, null, 'esc-2 still open');
  const scope = m.decisions.find((d) => /^Scope:/.test(d.summary));
  assert.equal(scope._advice.length, 2, 'decision linked to RES-01 and ARC-01 advice');
  assert.equal(m.tasks[1350].artifacts.length, 3);
  assert.equal(m.tasks[1355].artifacts.length, 2);
  assert.match(m.tasks[1350].artifacts[0].path, /^artifacts\/1350\//);
});

test('closed demo: everything done, only ORC left active', () => {
  const m = D.derive(D.parseJsonl(fx('events.demo-closed.jsonl')));
  assert.ok(m.project.closed);
  for (const t of Object.values(m.tasks)) assert.equal(t.lane, 'done');
  const active = Object.values(m.agents).filter((a) => a.status !== 'released').map((a) => a.id);
  assert.deepEqual(active, ['ORC-01']);
});

test('tasqx adapter: native export -> enrichment map', () => {
  const tq = D.tasqxAdapter(JSON.parse(fx('tasqx-export.json')));
  assert.equal(tq[1362].priority, 'H');
  assert.equal(tq[1362].due, '2026-10-14');
  assert.deepEqual(tq[1350].tags, ['+cli', '+perf'], 'role-* and m* tags dropped');
  assert.equal(tq[1350].estimate, '2h');
  assert.equal(tq[1350].tracked, '52m');
  const m = D.derive(D.parseJsonl(fx('events.demo.jsonl')), tq);
  assert.equal(m.tasks[1350].tq.urgency, 7.8);
});

test('malformed lines are skipped, unknown types are kept as activity', () => {
  const ev = D.parseJsonl('{"ts":"2026-10-15T08:00:00Z","actor":"x-ORC-01","type":"task_create","task":"1","summary":"a","data":{}}\nnot json\n{"ts":"2026-10-15T08:00:01Z","actor":"x-DEV-01","type":"something_new","task":"1","summary":"b","data":{}}\n');
  const m = D.derive(ev);
  assert.equal(ev.length, 2);
  assert.equal(m.tasks[1].events.length, 2);
  assert.equal(m.agents['DEV-01'].role, 'Backend engineer');
});

test('tasqx adapter on a native export: tracked time from timer events, milestone and role tags', () => {
  const doc = {
    tasks: [{ id: 'u1', short_id: 7, status: 'done', priority: 'H', urgency: 6, tags: ['milestone-1', 'role-dev', 'cli'], estimate: 'PT1H', checks: [{ body: 'a', state: 'passed', position: 0 }], annotations: [] }],
    events: [
      { entity_id: 'u1', op: 'stop', payload: { tracked: 'PT1M' } },
      { entity_id: 'u1', op: 'done', payload: { interval_started: '2026-10-15T08:00:00Z', completed: '2026-10-15T08:30:00Z' } },
      { entity_id: 'other', op: 'stop', payload: { tracked: 'PT9H' } }
    ]
  };
  const tq = D.tasqxAdapter(doc);
  assert.equal(tq[7].tracked, '31m');
  assert.deepEqual([...tq[7].tags], ['+cli']);
  assert.equal(tq[7].milestone, 'm1');
  assert.equal(tq[7].role, 'role-dev');
  assert.equal(tq[7].status, 'done');
  const m = D.derive(D.parseJsonl('{"ts":"2026-10-15T08:00:00Z","actor":"x-ORC-01","type":"task_create","task":"7","summary":"t","data":{"title":"t"}}\n'), tq);
  assert.equal(m.tasks[7].milestone, 'm1', 'milestone falls back to the tasqx tag');
});

test('tasqx wins on backlog fields PLN-01 edits in place; junk commits are ignored', () => {
  const log = '{"ts":"2026-10-15T08:00:00Z","actor":"x-PLN-01","type":"task_create","task":"8","summary":"old","data":{"title":"old","role":"role-fed","checks":["c1"]}}\n' +
    '{"ts":"2026-10-15T08:01:00Z","actor":"x-DEV-01","type":"delivered","task":"8","summary":"done","data":{"commit":"-"}}\n';
  const tq = D.tasqxAdapter({ tasks: [{ id: 'u8', short_id: 8, title: 'new title', tags: ['role-qa', 'm2'], depends_on: ['u9'], checks: [{ body: 'c1', position: 0 }, { body: 'c2', position: 1 }] }, { id: 'u9', short_id: 9, title: 'dep' }] });
  const t = D.derive(D.parseJsonl(log), tq).tasks[8];
  assert.equal(t.title, 'new title');
  assert.equal(t.role, 'role-qa');
  assert.equal(t.milestone, 'm2');
  assert.deepEqual([...t.dependsOn], [9]);
  assert.equal(t.checks.length, 2);
  assert.equal(t.commit, null, 'commit "-" is not a commit');
});

test('a verdict after task_complete does not move a done task', () => {
  const L = (type, actor, data) => JSON.stringify({ ts: '2026-10-15T08:00:00Z', actor: 'x-' + actor, type, task: '5', summary: type, data: data || {} });
  const log = [L('task_create', 'PLN-01', { title: 't', checks: ['a'] }), L('assign', 'ORC-01', { to: 'x-DEV-01' }), L('delivered', 'DEV-01'),
    L('review_pass', 'QA-01', { checks: { 1: 'pass' } }), L('merged', 'DEV-01', { commit: 'abcdef1' }), L('task_complete', 'ORC-01'),
    L('task_start', 'PRD-01'), L('review_pass', 'PRD-01'), L('merged', 'DEV-01', { commit: 'abcdef1' })].join('\n');
  const t = D.derive(D.parseJsonl(log)).tasks[5];
  assert.equal(t.lane, 'done');
  assert.equal(t.checkState['1'], 'pass');
});

test('a finding keeps its kind, so ux findings get their own label', () => {
  const log = [
    { ts: '2026-10-15T10:00:00Z', actor: 'x-QA-01', type: 'review_pass', task: 7, data: { findings: [{ severity: 'major', kind: 'ux', what: 'no way back from settings' }, { severity: 'minor', what: 'typo' }] } },
  ].map((e) => JSON.stringify(e)).join('\n');
  const f = D.derive(D.parseJsonl(log)).tasks[7].findings;
  assert.equal(f.map((x) => x.kind).join(','), 'ux,');
});

test('a held hire shows until the guard logs room again, and a gate refusal marks the task for re-review', () => {
  const e = (type, actor, task, data) => JSON.stringify({ ts: '2026-10-17T10:33:00Z', actor, type, task, summary: type, data: data || {} });
  const head = [e('task_create', 'ky-PLN-01', 8, { title: 't' }), e('merged', 'ky-DEV-02', 8, { commit: '9dc296b' }),
    e('gate', 'swarm', 8, { why: 'main took a different change in 9dc296b than the reviewed commit cdd1c0b' }),
    e('hold', 'swarm', null, { session: 'ky-REV-01', why: 'the machine is under strain (yellow: swapping 287 pages/s, load 1.02 per core)' })];
  // The keyq run: main took a rebased change, and the re-review hire waited for the machine.
  let m = D.derive(D.parseJsonl(head.join('\n')));
  assert.equal(m.project.held.session, 'ky-REV-01');
  assert.match(m.project.held.why, /287 pages\/s/);
  assert.equal(m.tasks[8].sub, 'regate');
  assert.match(m.tasks[8].gateWhy, /cdd1c0b/);
  m = D.derive(D.parseJsonl(head.concat(e('capacity', 'swarm', null), e('review_assign', 'ky-ORC-01', 8, { to: 'ky-REV-01' })).join('\n')));
  assert.equal(m.project.held, null, 'room again');
  assert.equal(m.tasks[8].lane, 'review');
});

test('markdown for ORC-01\'s chat replies: blocks and inline marks, and nothing executable', () => {
  const md = (x) => JSON.parse(JSON.stringify(D.markdown(x)));
  const b = md('Status of **keyq**:\n\n- `--sort` merged\n- see [spec](https://example.com/s)\n\n1. review\n2. test\n\n```\nnpm test\n```\n### Next\nline one\nline two');
  assert.deepEqual(b.map((x) => x.t), ['p', 'ul', 'ol', 'code', 'h', 'p']);
  assert.deepEqual(b[0].lines[0].map((s) => [s.t, s.text]), [['text', 'Status of '], ['b', 'keyq'], ['text', ':']]);
  assert.deepEqual(b[1].items[0].map((s) => s.t), ['code', 'text']);
  assert.deepEqual(b[1].items[1][1], { t: 'a', text: 'spec', href: 'https://example.com/s' });
  assert.equal(b[2].items.length, 2);
  assert.equal(b[3].text, 'npm test');
  assert.equal(b[4].level, 3);
  assert.equal(b[5].lines.length, 2, 'a single newline is a line break');
  // A javascript: link stays text, and HTML is just text (the page sets textContent, never innerHTML).
  const x = md('[x](javascript:alert(1)) <img src=x onerror=alert(1)>');
  assert.ok(x[0].lines[0].every((s) => s.t === 'text'));
  assert.equal(x[0].lines[0].map((s) => s.text).join(''), '[x](javascript:alert(1)) <img src=x onerror=alert(1)>');
  assert.deepEqual(md('a *b* c_d_e').map((y) => y[0] ? y : y.lines[0].map((s) => s.t))[0], ['text', 'i', 'text'], 'snake_case is not italic');
});

test('replay (until, span): the board at a moment of the real log is the board as it was then', () => {
  const ev = D.parseJsonl(fx('events.real.jsonl'));
  const sp = D.span(ev);
  assert.deepEqual([...sp], [Date.parse(ev[0].ts), Date.parse(ev[ev.length - 1].ts)]);
  const first = ev.find((e) => e.type === 'task_complete');
  const m = D.derive(D.until(ev, Date.parse(first.ts)));
  assert.equal(Object.values(m.tasks).filter((t) => t.lane === 'done').length,
    new Set(D.until(ev, Date.parse(first.ts)).filter((e) => e.type === 'task_complete').map((e) => e.task)).size, 'done then = completed by then');
  assert.ok(D.until(ev, Date.parse(first.ts)).includes(first), 'the event at that moment is in'); assert.equal(m.tasks[first.task].lane, 'done');
  assert.ok(Object.values(m.tasks).some((t) => t.lane !== 'done'), 'work still open at that moment');
  assert.equal(m.project.closed, null, 'not closed yet');
  assert.deepEqual(D.derive(D.until(ev, sp[1])).tasks, D.derive(ev).tasks, 'the last moment is the whole run');
  assert.equal(D.until(ev, sp[0] - 1).length, 0);
  assert.equal(D.span([]), null);
  assert.equal(D.until([{ ts: 'not a time', type: 'x' }], sp[1]).length, 0, 'an event without a time is left out');
});
