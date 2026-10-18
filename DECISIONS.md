# Dashboard build decisions

Choices made while building `dashboard.html` from `swarm-dashboard-handoff/`, where the handoff left a case open or the mockup and the spec differed.

1. **Built on the mockup itself.** The page is the mockup's template, its view model (`renderVals`) and its ~50-line renderer, with `reference/swarm-derive.js` embedded unchanged as `window.SwarmDerive`. The demo generator is gone. `test/derive.test.js` runs the handoff's tests against the copy inside the page.
2. **Live re-renders keep what you look at.** Each render rebuilds the DOM, then restores focus and caret, scroll positions, open `<details>`, and drawers that already slid in (they do not slide again). Elements are matched by their tag, aria-label and role path. Pulses keep their phase across renders.
3. **Toggles beat inline styles.** In the mockup the hover, pressed and selected rules lost to inline styles, so a pressed "Hide done" or a selected card did not show it. Those rules now use `!important`.
4. **Phone layout scrolls.** At under 768 px the header rows take more than the screen, and the mockup's fixed-height page left the board with no height. Under 768 px the page scrolls vertically, and the board keeps 85 % of the viewport with its own scrolling. Drawers and the lightbox are `position: fixed`.
5. **An empty tasqx export counts as none.** `swarm dashboard` writes `[]` until the first export lands, so the page never polls a missing file; an export with no tasks hides the tasqx fields as if there were no file. If the file is missing anyway, the page checks it every 30 s instead of every 2 s.
6. **tasqx project = session prefix.** ORC-01 now names the tasqx project after the prefix, so `swarm dashboard` can export it with `tasqx export project:<prefix>`. No new log field.
7. **Refused artifact paths** (scheme, absolute path, `..`, `?`, `#`) render the missing-image placeholder with their path, and are never requested.
8. **The escalation banner hides per escalation.** Closing it stores that escalation's id; a newer escalation shows it again.
9. **"Waiting" state.** With no events yet the header reads "Waiting" with a still dot, and a notice says how to start the swarm.
10. **TST gets computer use** in `plugins/manifest` (for native apps only), and its add-on says to screenshot terminal output through Playwright, so nothing else on the user's screen lands in the evidence.
11. **tasqx owns the backlog fields.** PLN-01 revises tasks in place in tasqx (a retag, a longer title, a new check), while the log's `task_create` is append-only and goes stale. With an export present, the title, role, milestone, dependencies and check list come from tasqx; lanes and check results still come from the log. A check with no result in the log shows its tasqx state, marked "tasqx". Found in the end-to-end run, where #1361 was retagged role-fed → role-qa.
12. **The native `tasqx export` differs from the handoff fixture.** It has no `tracked_seconds` (tracked time is the sum of the `stop` and `done` timer intervals in the export's `events`), and milestones may be tagged `milestone-1` as well as `m1`. The adapter handles both, and the panel shows the tasqx status, flagged when it disagrees with the lane.
13. **Only hex commits are commits.** A worker that logs `"commit":"-"` (a spec task) no longer shows "-" as a commit.
14. **The card's id row wraps** so a long badge ("awaiting reviewer") moves under the id instead of running out of the card. The badge itself still never wraps.
15. **A completed task stays Done.** A late or duplicate verdict, a `merged`, or an acceptance run's `task_start` after `task_complete` is recorded (checks, findings, activity) but does not move the task back. Only a new `assign`/`reassign` reopens it. Found when PRD-01 logged its m1 acceptance as `review_pass` on merged #1358 and the card jumped from Done to Test.
16. **Hires and releases of non-session names stay in the activity only.** ORC-01 once released "tipcalc-ORC-01 (dup 49dae7d4)", which would have become a phantom agent.
17. **"tier:" instead of "↑".** The log says that a hire departed from the roster's model, not in which direction, so the roster no longer draws an up-arrow for a hire that moved down.
18. **Replay re-derives, it does not snapshot.** A replay feeds `SwarmDerive.derive` the events up to the moment shown (`SwarmDerive.until`), so it needs no new log fields and shows what the live page showed then. The tasqx export is the current one, so titles and tags are today's; lanes, checks and verdicts come from the log as they were. The page's "now" becomes the replay moment, so silence rings and ask timeouts read as they did.

Skipped from the spec: the 150 ms fade for a card that changes lane (optional in the spec).
