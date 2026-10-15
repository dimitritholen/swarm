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
