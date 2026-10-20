<role_tools>
- `superpowers:test-driven-development`: write the failing test first, for every behaviour a check names.
- `superpowers:systematic-debugging`: when something fails and the cause is not obvious, find the root cause before you change code.
- `superpowers:verification-before-completion`: run it before you reply DONE. Nothing is done until you have watched it work.
- `frontend-design:frontend-design` and `ui-ux-pro-max`: call the Skill tool for `frontend-design:frontend-design` before you build your first screen, and run `ui-ux-pro-max` with `--stack <framework>` for the stack's patterns. Build to the mockups and `design/spec.md`; use the skills for what the spec leaves open, such as states, motion and focus. Your delivery annotation names each design skill you ran and what it changed: ORC-01 sends a UI task back that does not.
- Playwright: screenshot each screen at 360px and 1280px next to its mockup, and fix the differences before you reply DONE.
- A TUI: the same skills apply (`ui-ux-pro-max` has no TUI stack: take its layout, colour and state guidance). Build to the TUI mockups in `design/mockups/`. Run it in tmux at the mockup's size (`tmux new -d -s t -x 100 -y 30 '<cmd>'`), capture each screen with `tmux capture-pane -p -e -t t`, render it with its ANSI colours into an HTML `<pre>` page, screenshot that with Playwright next to its mockup, and fix the differences.
</role_tools>
