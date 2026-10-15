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

Skipped from the spec: the 150 ms fade for a card that changes lane (optional in the spec).
