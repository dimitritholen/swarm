> **Archived.** Built in October 2026 as a team of Claude Code agents: one orchestrator that never writes code, workers hired from a roster of 33 positions, review by a different worker, and a replay log with a live dashboard. It was an experiment in running a project unattended and is no longer developed. Bundled third-party plugins keep their own licences, see `plugins/*/SOURCE`.

<h1>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/logo/swarm-logo-on-dark.svg">
    <img src="assets/logo/swarm-logo-on-light.svg" alt="Swarm" width="180" height="45">
  </picture>
</h1>

A team of Claude Code agents that takes a project from a one-line idea to a finished, reviewed result on its own. One orchestrator, **ORC-01**, acts as product owner and project manager. It never writes code itself. Instead it:

- hires the workers it needs from a fixed roster of 33 positions
- has a planner (PLN-01) split the work into tasks in [tasqx](#requirements), each with acceptance checks and a project-wide Definition of Done
- briefs each worker and has every result reviewed by a different worker
- records each decision and its reason
- releases workers when they're done

Everything that happens is appended to a replay log, and a live dashboard shows who is hired, who is working, and the full history.

```text
              you: "Project: a CLI that counts words in a file. Go."
                                     │
                                     ▼
 ┌──────────────────────┐  hire / brief / review   ┌───────────────────┐
 │ wordcount-ORC-01     │ ───────────────────────> │ wordcount-DEV-01  │
 │ product owner + PM   │ <─────────────────────── │ wordcount-QA-01   │
 └──────────┬───────────┘    DONE / PASS / FAIL    └─────────┬─────────┘
            │  tasks, checks, rulings                        │
            ▼                                                ▼
         tasqx  ─────────  .swarm/events.jsonl  ───>  dashboard.html
```

## Requirements

- **Claude Code** (`claude` on your PATH), with support for background sessions (`claude --bg`)
- **tasqx** on your PATH. It is the swarm's shared backlog and memory, and every session gets its MCP server from `plugins/mcp.json`.
- `jq` and `python3`. Both ship with macOS.
- `node` and `npx`, for the MCP servers the workers get (Context7, and Playwright for the roles that need it)
- `~/.local/bin` on your PATH
- Optional: the **lessons** CLI ([claude-lessons](https://github.com/dimitritholen/claude-lessons)). With it, workers get up to 3 traps that earlier projects' reviews caught (`swarm lessons`), and ORC-01 files this run's new ones at close. Without it the swarm runs as before.
- For computer use (UXD, VIS, FED, MOB, QA, TST, A11): macOS and a Pro or Max plan. For MOB: Xcode, and the Android SDK if the app targets Android.

## Install

Link the two commands onto your PATH once. Kit edits then apply to every project.

```sh
ln -sf ~/projects/swarm/bin/swarm     ~/.local/bin/swarm
ln -sf ~/projects/swarm/bin/swarm-log ~/.local/bin/swarm-log
swarm install     # marketplace plugins and MCP packages the roles use (see Tools and skills)
swarm check       # starts each role once and confirms it loads exactly its tools
```

## Getting started

Link the commands once (see [Install](#install)), then pick the way in that fits what you have.

**A. A new project from an idea or a PRD** (best results: a written PRD)

```sh
mkdir ~/projects/linkcheck && cd ~/projects/linkcheck
cp ~/Desktop/PRD.md .                        # optional, and the best input: see "Writing a PRD" below
git init -q && git add . && git commit -qm "Add the PRD"
claude                                       # once per new folder: accept the trust prompt, then /exit
SWARM_BG=1 swarm start "Build linkcheck as PRD.md describes. Plan the work yourself."
swarm dashboard                              # second terminal: watch it in the browser
```

Without a PRD, a one-line idea works too: `swarm "Project: a CLI that counts words in a file. Go."`.

**B. A feature on an existing repo**

```sh
cd ~/projects/my-app                         # any repo; commit or stash your changes first
SWARM_BG=1 swarm start "Add CSV export to the reports page, as docs/csv-export.md describes."
```

Started on `main`, `master`, `develop` or `trunk`, the swarm makes its own branch `swarm/<folder>` and works only
there: your branch stays exactly as it was. Started on another branch (`git switch -c feature/csv` first), it uses that
one. `swarm branch` prints it. Nothing is ever pushed.

**While it runs**

- **The dashboard** shows the plan, every task moving through build, review, test and merge, who is hired, the cost
  and the machine. Its chat (bottom right) talks to ORC-01: `swarm say "<text>"` does the same from a terminal.
- **Questions for you** (escalations) appear on the dashboard with answer buttons, and as a desktop notification.
  Say "decide details yourself and do not escalate" in your first message if you want none.
- **Stop and continue later:** `swarm stop` ends every session and keeps all work; `swarm restart` picks the run up
  again, also after a reboot.
- **Your machine stays usable:** the guard eases off when the machine is under strain (it pauses workers and resumes
  them when it calms).

**When it is done**

ORC-01 closes the project itself once the product owner role (PRD-01) has accepted it. The result is on the swarm's
branch, reviewed and tested task by task. Then:

```sh
swarm verify                                 # the log against tasqx and git: expect "issues": []
git log --oneline "$(swarm branch)"          # what was built
gh pr create --head "$(swarm branch)"        # on an existing repo: open a PR from the swarm's branch
```

**What to expect.** `swarm cost` shows what a run costs. Much of the
time goes into review and acceptance rounds: the reviewers and the product owner send real defects back (a crash on
large input, an untested edge case, a README example that does not run) before anything merges.

**Writing a PRD.** State the problem, the users, the goal, what is in scope and what is not, a few examples with the
exact output you expect ("input A prints B, exit 1"), a quality bar (speed, platforms) and the stack and test
command. No task list: the swarm researches the hard parts, writes the spec and plans the tasks itself, and every
example becomes an acceptance check.

> Run each project from its own folder, never from the kit folder. The folder you run `swarm` in is the project: its
> name becomes the session prefix (`linkcheck-ORC-01`) and the tasqx project. `SWARM_PREFIX=<name>` overrides it.
> A folder that is not yet a repo gets `git init` and a first commit; `.swarm/` (log, artifacts) stays out of git.

In a second terminal, start the dashboard:

```sh
swarm dashboard          # shows an info block with http://localhost:8765/dashboard.html
```

In nodeterm, add a **Browser** node and point it at that URL.

> ⚠️ ORC-01 and every worker run with `--permission-mode bypassPermissions` (set by `swarm worker-flags`), which means any agent can run any command without asking. That is what makes the swarm autonomous. Run it in a sandbox, VM or throwaway folder, and never run it with production credentials on hand. `swarm config permissions dontAsk` switches to Claude Code's unattended mode, where the kit's tools run and anything else that would ask is denied; `swarm config sandbox 1` fences workers' shell commands; and swarm-hooks denies `git push`, `sudo` and changes outside the project in every mode.

## Commands

| Command | What it does |
|---------|--------------|
| `swarm ["<idea>"]` / `swarm start ["<idea>"]` | Starts `<prefix>-ORC-01` in the current folder, with the idea as its first message. Creates a git repo with a first commit if there is none, builds on a branch of its own (`swarm/<prefix>` when started on main, master, develop or trunk; refuses a tree with uncommitted changes first), keeps `.swarm/` out of git, and trusts the folder for Claude Code. Refuses when this project's ORC-01 is already running, or when the tasqx project of this prefix is archived from an earlier run (tasqx cannot delete a project, so use another folder name or `SWARM_PREFIX`). With `SWARM_BG=1`, ORC-01 starts as a background session (`claude attach <prefix>-ORC-01` opens it). |
| `swarm help` | Prints usage |
| `swarm dashboard [port]` | Serves the live dashboard for this folder, on the first free port from 8765 up unless you give one. Its Pause, Resume and Stop buttons control this project's swarm; only the page itself can use them (a required header and a localhost check keep other sites out). |
| `swarm prefix` | Prints this folder's session prefix |
| `swarm branch` | Prints the branch the swarm builds on: `swarm/<prefix>` when it was started on main, master, develop or trunk, else the branch it was started on (recorded in `.swarm/branch`) |
| `swarm lessons <task-id>` | Up to 3 lessons from earlier projects that match the task's title and description, for this repo's stack (the lessons CLI, by keyword). Workers read them after the brief: builders avoid the traps, reviewers and testers check for them. Prints nothing without the CLI or a match. |
| `swarm findings` | This run's blocker and major review and test findings and PRD-01's rejected gaps, one line each: what ORC-01 distils into lessons at close |
| `swarm roster` | Prints the roster, without the roles switched off for this project |
| `swarm roles [on\|off ROLE... \| preset small\|all] [--global]` | Shows or switches which roles this project (or, with `--global`, every project) may hire. A switched-off role is left out of `swarm roster` and its hire is refused. PLN, QA and TST, and the last builder, stay on. `small` keeps PRD, PLN, ARC, DEV, FED, REV, QA and TST. |
| `swarm plugins [ROLE]` / `swarm plugins add\|rm ROLE\|shared ENTRY` | Shows each role's plugins, or adds or removes one for this project (`.swarm/manifest`). For every project, edit `plugins/manifest`. An entry is a folder in `plugins/`, a marketplace id, `playwright` or `computer-use`. |
| `swarm config [KEY N]` | Machine-wide settings in `~/.config/swarm/config`, and the memory free right now. `max-agents` caps the workers running on this machine across all projects (ORC-01 aside); a hire or wake beyond it is refused until one ends (0, the default, means no limit). `min-free-mem` (default 20) refuses a hire or wake while less than that percentage of memory is free. `pause-free-mem` (default 10) is where the guard starts pausing swarms. `playwright-slots` (default 2) is how many `swarm pw` runs go at once (0 means no limit). `heartbeat-min` (default 20) is how long a project may stay quiet before the guard wakes its ORC-01. `orc-context-k` (default 110) is the context, in thousands of tokens, above which ORC-01 is stopped while idle and started fresh from tasqx and the log at its next wake, with a digest of the open work. `guard-idle-min` (default 30) is how long the guard keeps beating with no swarm session running at all before it ends; a wake or a hire starts it again. `permissions` (default `bypassPermissions`) set to `dontAsk` starts every session in Claude Code's unattended mode: the kit's tools (Bash, file edits, its MCP servers, messaging) run, and anything else that would ask a person is denied rather than left waiting. `sandbox` (default 0) set to 1 runs every worker's Bash commands in Claude Code's sandbox: writes only in the project, the temp folder and the usual build caches (`~/.cargo`, `~/.npm`, `~/.cache`, `~/Library/Caches` …), with `swarm` and `tasqx` exempt and ORC-01 never sandboxed. `swarm config` also lists the projects the guard watches. |
| `swarm cost [--json]` | This project's tokens and estimated cost so far, in total and per session, read from Claude Code's own session transcripts and priced from the kit's `prices` file (list prices per million tokens; edit it when they change). An estimate: on a subscription you pay no per-token price, but the figure still shows where the usage goes. The dashboard shows the total in its header and each session's share on its chip. |
| `swarm budget [USD\|off]` | This project's spending limit, in `.swarm/config`. The guard checks the estimate every 2 minutes: at 80% you get a notification, and at 100% it pauses the whole swarm (logged as `pause`) and tells you. Hires and wakes are refused over budget, and `swarm resume` (or the dashboard's Resume) waits until you raise the budget. |
| `swarm say "<text>"` | A message from you to ORC-01, the dashboard's chat (the round button bottom right). Logged as `user_message`; an ended ORC-01 is woken with it at once, an idle one by its inbox watcher, and ORC-01 answers with `swarm chat msg-<n> "<reply>"`, which the chat shows next to your message. Use it to steer the swarm or ask what it is doing and why. Like `answer` and `permit`, it refuses to run inside a swarm session, and `swarm-log` refuses those event types from one, so a worker cannot speak in your name. |
| `swarm answer ESC-ID "<answer>"` | Answers an open escalation: logged as `answer`, which resolves it on the dashboard, and an ended ORC-01 is woken with it at once. The dashboard's answer buttons run this. |
| `swarm worktree <task-id>` | Makes the task's git worktree, `.claude/worktrees/task-<id>` on branch `task/<id>`, the one way every worker does it, and copies in the untracked files a build needs: what `.worktreeinclude` names (Claude Code's convention, gitignore syntax), else every `.env*` file. Prints the path; for an existing worktree, just the path. |
| `swarm test-cmd ["<command>"\|off]` | This project's test command, in `.swarm/config`. ORC-01 sets it once the project has tests. From then on a worker's turn cannot end on `DONE #<id>` while the command fails in the task's worktree: the swarm-hooks Stop hook sends the worker back with the last lines of output. |
| `swarm resources [--json]` | The machine as the resource manager sees it: its strain over the last minute (green, yellow, orange, red, from the swap-out rate and load per core, never from free memory alone), workers against the budget, heavy slots in use, and what the guard eased. `swarm config resources auto\|eco\|max` sets how much of the machine the swarm takes: `auto` sizes it to the hardware (a worker per 2.5 GB, one heavy slot per 4 cores and per 4 GB), `eco` leaves more for you, `max` gives the swarm the machine (red at pressure level 4 still eases it). The dashboard shows it as the Machine chip in its header. `test/soak.sh` times foreground work against a loaded machine, by hand. |
| `swarm heavy <command...>` | Runs a build or test suite in one of the machine's heavy slots (`swarm config heavy-slots N`, default one per 4 cores and per 4 GB, at least 1), waiting for a free one, with its parallelism capped to its share: `CARGO_BUILD_JOBS`, `MAKEFLAGS=-j` and Node's `--max-old-space-size`. Workers never type it: swarm-hooks routes their builds and test suites through it, and browser test runs through `swarm pw`. |
| `swarm pw <command...>` | Runs a browser test suite (`swarm pw npx playwright test`) in one of the machine's `playwright-slots`, waiting for a free one. Workers run every browser suite through it. A slot is held exactly as long as the command runs, so a crashed run never blocks one. |
| `swarm guard` | The guard, started by `swarm start`, one per machine. It **supervises** every open project (registered by `swarm start`, dropped at close or stop): when ORC-01's session has ended, it wakes it with the replies that came in after its last turn (at most every 2 minutes), with the workers that look stuck (waiting for input, silent for 15 minutes, or ended without answering their last brief; at most every 15 minutes), or after `heartbeat-min` (default 20) quiet minutes without an open escalation. It **completes** a task in tasqx and logs `task_complete` as soon as the task has a review pass, a test pass when a test was assigned, and a `merged` event, so finished work does not wait for ORC-01's next turn. It does so only when the swarm's branch took exactly the reviewed change (`review_pass` names the commit; compared by patch id, so a rebase onto a newer tip passes): anything else, such as a change made after the review, is logged as `gate` with the reason and left to ORC-01. An ORC-01 that is running but idle is stopped (logged as `orc_stop`) when it has no live inbox watcher while news waits in the log, or when its context passed `orc-context-k`; the wake that follows resumes it, or starts it fresh (`orc_fresh`). When every task is complete and the last acceptance verdict is ACCEPT, it wakes ORC-01 to close the project (stopping an idle one first); after `project_close` it ends every session of the project still running (ORC-01 once its turn is over) and drops the project from the registry. The stuck workers also go to `.swarm/stuck`, where ORC-01's inbox watcher picks them up while ORC-01 runs. It sends a desktop notification for every new escalation and every session that waits on a person, and tells you when ORC-01 does not respond to three wakes or a project stays idle through three heartbeats. Each wake is logged as `wake`. It also **guards memory**: every 20 seconds: when memory drops under `pause-free-mem` while two or more swarms run, it pauses the newest swarm whole (ORC-01, workers and their child processes, with SIGSTOP), one swarm at a time. Once memory is back at `min-free-mem` it resumes the last one it paused. It never pauses the last running swarm, so with enough memory, or a single swarm, it does nothing. It logs `pause` and `resume` to the swarm's log, and the dashboard shows a Paused banner. It stops a minute after the last project leaves the registry, or after `guard-idle-min` minutes with no swarm session running, and resumes everything it paused when it stops. `swarm start`, every hire and every wake start it again if it is not running. |
| `swarm worker-prompt [SESSION]` | Prints the shared worker prompt, plus that role's add-on if it has one |
| `swarm hire SESSION [--model M --effort E] "<first message>"` | Starts a worker, the one way ORC-01 hires: checks the hire gate (a switched-off role, `max-agents` or the worker budget, strain, memory, the spending budget) and starts nothing when it refuses, exiting 1 with the reason; otherwise starts `claude --bg` with the session's isolation flags, its role's plugins and the worker prompt. (`claude --bg $(swarm worker-flags …)` cannot refuse: `claude --bg` ignores an option it does not know, so a refused hire would start without any of the kit's flags.) |
| `swarm worker-flags SESSION` | Prints the flags that give a session its tools: isolation, the shared MCP servers and the role's plugins. `swarm hire` uses it; for a hire, use `swarm hire`. |
| `swarm wake SESSION "<message>"` | Resumes a worker whose background session has ended, under the same session id and with its context, and hands it the message. ORC-01 uses it instead of hiring again. |
| `swarm pause` / `swarm resume` / `swarm stop` | This project's whole swarm, ORC-01 included. `pause` freezes every session and every process they run until `resume`; the memory guard never resumes or counts a swarm you paused. `stop` ends them all the way `release` ends one worker. The dashboard's Pause, Resume and Stop buttons run these. Each is logged as `pause`, `resume` or `stop` by `swarm`. |
| `swarm restart` | Continues a stopped run: registers it with the guard again and starts a fresh ORC-01 from tasqx and the log, with a digest of the open work. The worktrees and branches of open tasks are where `stop` left them. |
| `swarm merge <task-id>` | The builder's merge step: fast-forwards the swarm's branch to `task/<id>`, only when that is exactly the change the last review passed (and the test, when one was assigned). Anything changed since goes back for review first. |
| `swarm release SESSION` | Stops a worker and every process it left running: its own process tree, plus whatever it detached (a dev server, a build, a background command), found by the `CLAUDE_CODE_SESSION_ID` Claude Code puts in each tool command's environment. TERM first, KILL after 5 seconds. Works on a session that already ended by itself. `claude stop` alone leaves those processes behind. ORC-01 is not released this way. |
| `swarm verify` | Checks this project's replay log against tasqx, git and `.swarm/artifacts/`, using the dashboard's own rules. Prints a JSON summary and exits 1 on any issue. |
| `swarm install` | Installs the marketplace plugins in `plugins/manifest` (left disabled for your own sessions) and pre-fetches the pinned MCP packages |
| `swarm install <owner>/<repo>[@ref]` | Vets a plugin or skill repo before any worker gets it, since workers run unattended with their permissions bypassed. It lists what the plugin adds and what that costs each session on every step, and flags what it could do unseen: hooks on every tool call, scripts that use network tools, read credentials or run encoded code, and text that tries to steer the agent. A read-only model review (no MCP servers, none of your setup, run outside the repo) says what it does, which roles it suits and what it duplicates. It then asks; a ✗ flag defaults to No and needs `--force`, which the review cannot override. On yes it vendors the plugin into `plugins/<name>` at its pinned commit, with `SOURCE` and `VETTING.json`, and adds it to those roles in `plugins/manifest`. `--plugin NAME` picks one from a marketplace repo, `--roles A,B` overrides the suggestion, `--yes` skips the question. A local folder works too. |
| `swarm check [ROLE...]` | Starts each role headless (one haiku call each) and fails if it loads a plugin, MCP server, skill or memory it should not, or misses one it should |
| `swarm-log <actor> <type> <task\|-> "<summary>" '[json]'` | Appends one event to the replay log |

## How it works

**Lifecycle.** ORC-01 works each project through seven phases: intake → spec → plan → execute → verify → integrate → close. It decides scope itself and messages you only when:
- the goal is unclear enough that a wrong guess would waste the whole project
- an action is irreversible or outward-facing (deploy, publish, spend money)
- the swarm is stuck
- it needs credentials that no worker has

**Planning.** ORC-01 hires PLN-01 to turn the approved scope into a backlog:
- a **Definition of Done** for the project, stored once as a standing tasqx memory entry
- vertical-slice milestones, the first one running end to end
- tasks of an hour or less of agent time for one role each, with a verb-first title, 3 to 7 binary checks, real dependencies only, a `role-<code>` tag and a milestone tag

ORC-01 reviews the plan against the goal and sends it back with specific gaps until it holds.

**Hiring.** ORC-01 starts each worker as a background Claude session:

```sh
swarm hire DEV-01 --model sonnet --effort medium \
  "You are my-idea-DEV-01, Backend engineer. Strong at: … Your orchestrator is my-idea-ORC-01. …"
```

It hires only the roles the plan needs and releases them with `swarm release <SESSION>` when their work is done.

**Tools and skills.** Every session, ORC-01 included, starts from a clean setup. `swarm worker-flags` removes everything personal:
- your plugins and skills
- `~/.claude/CLAUDE.md`, your hooks and auto-memory
- the claude.ai connectors (Gmail, Slack, Stripe, …)
- the Chrome extension

It then adds two layers:
- **Every session:** tasqx and Context7, from `plugins/mcp.json`, caveman (always on, so agent-to-agent messages stay terse), and swarm-hooks, which logs a session that waits on a person (`waiting`) and every reply line that ends a turn (`reply`), so the guard can notify you and hand both to ORC-01, and which denies `git push`, `sudo`, `rm -r` on a path outside the project and file edits outside the project, even under `bypassPermissions`.
- **Builds:** with [sccache](https://github.com/mozilla/sccache) installed (`brew install sccache`), every session gets `RUSTC_WRAPPER=sccache`, so a Rust build in a fresh task worktree reuses what earlier worktrees compiled.
- **Roles that must see a page** (UXD, VIS, FED, QA, TST, PEN, A11, PRF): Playwright, headless, with its own browser profile per worker, from `plugins/mcp-playwright.json`.
- **Roles that devise or build tasks** (ORC, PLN, PRD, ARC, DEV, FED, MOB, INT, DAT, MLE): ponytail, always on, against over-engineering in the plan and the code.
- **Per role:** the plugins on that role's line in `plugins/manifest`. Each role's add-on tells the worker when to use them (`<role_tools>`).

| Roles | Gets |
|-------|------|
| PRD, BIZ | product-management (`write-spec`, `competitive-brief`) |
| UXR, UXW, A11 | design (`user-research`, `research-synthesis`, `ux-copy`, `accessibility-review`, `design-critique`) |
| LEG | legal (`compliance-check`, `legal-risk-assessment`) |
| UXD | ui-ux-pro-max, frontend-design, design, computer use |
| VIS | ui-ux-pro-max, computer use |
| FED | superpowers, ui-ux-pro-max, frontend-design, computer use |
| DEV, INT, DAT, MLE | superpowers (`test-driven-development`, `systematic-debugging`, `verification-before-completion`) |
| MOB | superpowers, mobile (mobile-mcp, XcodeBuildMCP), computer use |
| SEC | Trail of Bits `insecure-defaults`, `supply-chain-risk-auditor` |
| REV | Trail of Bits `differential-review` |
| QA | Trail of Bits `property-based-testing`, `mutation-testing`, design (`design-critique` on its user walk), computer use |
| TST | computer use (native apps only; screenshots go through Playwright) |
| PEN | Trail of Bits `static-analysis` (Semgrep, CodeQL), `fp-check` |
| PRF, A11 | Lighthouse and pa11y through `npx`, named in their add-ons, with no plugin needed |
| WRI | Anthropic `document-skills` (docx, pdf, xlsx, pptx) |
| MKT | marketing-skills (`copywriting`, `copy-editing`) |
| ORC, PLN, ARC | ponytail (PRD and the builders get it on top of their row) |
| RES, DBA, OPS, SRE, REL, FIN, DRL, SUP | the shared layer only |

**Sources:**
- **Community skills** are copied into `plugins/<name>/` at a pinned commit. Each folder's `SOURCE` file names the upstream repo and commit, and its licence sits next to it.
- **Marketplace plugins** (`frontend-design`, `document-skills`, `ponytail`) come from their marketplaces through `swarm install`.

**Computer use** controls the real screen, which every worker shares with you. `swarm start` turns it on for the project folder, and every role without `computer-use` on its manifest line is denied it. Workers use Playwright for anything a browser can show.

**Models.** Each roster row has a default model:
- `opus` for judgment roles: planning, specs, architecture, security, review, QA
- `sonnet` for building and writing roles
- `haiku` for rote roles: release notes, cost tracking, support triage

ORC-01 moves a hire down a tier for narrow, fully specified work, and up (to `opus` or `fable`, with `--effort high`) for novel or hard-to-undo work. A reviewer is never on a weaker model than the builder it reviews. A task that fails review twice goes to a fresh worker one tier up. Every hire logs its model, and the dashboard shows it next to the worker's name.

**Messaging.** ORC-01 and the workers talk through `SendMessage`. Briefs are short and point to the task in tasqx. Workers reply with fixed messages:

```text
DONE #1340
BLOCKED #1341: needs a database schema first
PASS #1340
FAIL #1340: check 3 (empty file returns 0) fails
```

**Spec and quality bar.** Every project gets a spec from PRD-01, however small:
- what an excellent result looks like, not just a working one
- known-answer examples, from input to expected output, including the hard cases

RES-01 or ARC-01 runs a spike on anything that depends on how the real world behaves, before any code is written. ORC-01 always has PLN-01 plan, and the spec's known-answer examples become checks.

**Review.** No task is done on the word of the worker who did it. A different worker reviews it against the task's checks. QA also checks a sample of the answers against an independent source, so output that is well formatted but wrong fails.

**Merging.** Each task is built in its own git worktree on the branch `task/<id>`. After a review PASS and a test PASS from TST-01 on the release build, ORC-01 sends `MERGE #<id>`. The builder then:
1. rebases onto the swarm's branch (`swarm branch`) and runs the tests
2. fast-forwards that branch with `swarm merge <id>`, which refuses anything but the reviewed and tested change
3. removes the worktree and the branch
4. replies `MERGED #<id>`

Only then is the task completed. A project closes only when `git worktree list` shows just the project folder.

**Acceptance.** At the end of each milestone, QA runs the whole product on the swarm's branch from a clean checkout. Then PRD-01 uses it as the target user would and replies ACCEPT or REJECT. Every gap becomes a new task.

**Advice.** Before a decision that is hard to undo, ORC-01 asks the role that knows the area (ARC-01, SEC-01, LEG-01, UXR-01, FIN-01) for an answer of at most 150 words. It makes the decision itself and records whose advice it took.

**Session prefix.** Every session is named `<prefix>-<role>`, and the prefix is taken from the project folder's name. That way several projects can run swarms at the same time without messaging each other's agents:

```sh
cd ~/projects/My\ Proj_2 && swarm prefix                    # My-Proj-2
SWARM_PREFIX=demo swarm                                     # starts demo-ORC-01
```

## Roles

ORC-01 hires from `prompts/roster.md`. Each role lists what it's strong at and what it's not for, and ORC-01 never assigns a task to a role that lists it under "not for".

| Phase | Roles |
|-------|-------|
| Discovery & product | PRD-01 product manager · PLN-01 delivery planner · RES-01 researcher · UXR-01 UX researcher · BIZ-01 business analyst · LEG-01 legal / compliance |
| Design | ARC-01 architect · UXD-01 UX/UI designer · VIS-01 visual / brand designer · UXW-01 UX writer · DBA-01 database engineer · SEC-01 security architect |
| Build | DEV-01 backend · FED-01 / FED-02 frontend · MOB-01 mobile · INT-01 integrations · MLE-01 ML / AI · DAT-01 data engineer |
| Quality | REV-01 code reviewer · QA-01 QA / test · PEN-01 security tester · PRF-01 performance · A11-01 accessibility · TST-01 tester |
| Release & ops | OPS-01 DevOps · REL-01 release manager · SRE-01 reliability · FIN-01 cloud cost |
| Docs & go-to-market | WRI-01 technical writer · MKT-01 marketing · SUP-01 support · DRL-01 developer relations |

A design team for a UI product: UXR-01 researches users, UXD-01 designs flows and screens, VIS-01 sets the look, and UXW-01 writes the interface text. FED-01 and FED-02 build in parallel, and A11-01 audits the result.

## The replay log

Each project gets `.swarm/events.jsonl`, append-only, one JSON event per line. Every agent writes its own events as they happen. A worker in a subfolder still reaches the right file, because `swarm-log` uses the nearest `.swarm/` at or above the current folder. Set `SWARM_LOG` to override.

```json
{"ts":"2026-10-14T22:15:02Z","actor":"wordcount-ORC-01","type":"hire","task":null,"summary":"Hired DEV-01","data":{"session":"wordcount-DEV-01","reason":"build the CLI"}}
{"ts":"2026-10-14T22:15:40Z","actor":"wordcount-ORC-01","type":"decision","task":null,"summary":"Use Go stdlib only","data":{"why":"zero deps","advised_by":["wordcount-ARC-01"]}}
{"ts":"2026-10-14T22:19:11Z","actor":"wordcount-QA-01","type":"review_pass","task":"1340","summary":"7/7 checks pass","data":{}}
```

**Event types**

| From | Types |
|------|-------|
| ORC-01 | `project_start` `project_close` `phase` `hire` `release` `task_create` `assign` `reassign` `decision` `advice_request` `message` `review_assign` `test_assign` `task_complete` `escalate` `stall` |
| Workers | `task_start` `delivered` `merged` `blocked` `review_pass` `review_fail` `test_pass` `test_fail` `accept` `reject` `advice` `decision` `message` |
| Any session, from Claude Code hooks (`plugins/swarm-hooks`) | `waiting` (a permission prompt or MCP dialog waits on a person; the guard notifies you) `reply` (a turn ended on a reply line such as `DONE #12`, sent or not) |
| `swarm` (the guard, and your controls) | `pause` `resume` `stop` `answer` `wake` `task_complete` `gate` `orc_stop` `orc_fresh` `throttle` `capacity` `permit` `user_message` |

Any event can carry `"artifacts":[{"path":"artifacts/<task>/<file>","caption":"…","kind":"screenshot"}]`. Workers save the files under `.swarm/artifacts/`, and the dashboard shows images as thumbnails on the task.

Each `message` event carries the full text, so the log captures the whole conversation, not just the outcomes.

Useful queries:

```sh
jq -r '"\(.ts) \(.actor) \(.type) \(.summary)"' .swarm/events.jsonl   # readable timeline
jq 'select(.type=="decision")' .swarm/events.jsonl                    # every ruling and why
jq -r 'select(.type=="hire") | .data.session' .swarm/events.jsonl     # who was hired
tail -f .swarm/events.jsonl                                           # follow live
```

## The dashboard

`swarm dashboard` serves `.swarm/` on localhost. The page re-reads the log every 2 seconds and shows:

- **Header:** the goal, the lifecycle phase, progress, a decisions log, Pause/Resume and Stop buttons for the whole swarm (Stop asks for a second click), "ORC-01 asleep" while its session has ended, and a banner whenever ORC-01 escalates to you (answer it there: one click per option, or in your own words), or the swarm is paused or stopped
- **Team:** a rail of every active worker (status, role, model), dimmed when its session has ended and ringed when it has been silent on a task for 15 minutes (live from `claude agents`), with a full roster grouped by roster section
- **Board:** five lanes (Backlog, Doing, Review, Test, Done) with search and filters by milestone, tag, priority, agent, needs-attention and waiting-on-dependencies
- **Task panel:** checks, findings, screenshots, delivery, dependencies, decisions with the advice behind them, and the task's full activity
- **Replay:** the Replay button plays the run back from its log, on a closed run or mid-run: the board, team, decisions and task panels as they were at each moment, at 1, 5 or 15 minutes a second, with a slider to jump anywhere and Live to return. It is read only: Pause, Stop, answers and chat are off while you replay, and live-only facts (sessions, cost, the machine) are hidden.

While it serves, `swarm dashboard` writes `.swarm/tasqx.json` every 15 seconds (`tasqx export project:<prefix>`), and the dashboard adds priority, urgency, tags, estimates and annotations from it. Without tasqx the page works on the log alone.

Filters are kept in the URL hash, so a filtered board can be bookmarked. Esc closes the lightbox, then the drawer; ← and → move through screenshots. The derivation rules are tested with `node --test test/`, and `DECISIONS.md` lists where the build departs from the design handoff.

Each project's dashboard takes the first free port from 8765 up and prints its URL.

## Customising

| File | Change it to |
|------|--------------|
| `prompts/roster.md` | Add, remove or retune roles and their default models. ORC-01 never hires a role that isn't listed here. |
| `prompts/ORC-01.md` | Change how the orchestrator plans, assigns, decides and escalates |
| `prompts/WORKER.md` | Change the rules every worker follows |
| `prompts/roles/<CODE>.md` | Give one role its own method and quality bar (see [Role add-ons](#role-add-ons)) |
| `plugins/manifest` | Give a role more or fewer plugins, or computer use. Add a plugin by copying its folder into `plugins/`, or by naming a marketplace id and running `swarm install`. Run `swarm check <CODE>` afterwards. |
| `plugins/mcp.json` | Change the MCP servers every session gets |
| `plugins/settings.json` | Change the Claude Code settings every session gets |
| `dashboard.html` | Change the live view. Its state is worked out from the log alone. |

### Role add-ons

Every worker gets `prompts/WORKER.md`. A role that needs its own method also gets `prompts/roles/<CODE>.md` appended after it. The code is the session name without its prefix and number, so `myapp-FED-02` reads `roles/FED.md`. Roles without a file run on the shared prompt alone. A role with extra tools has a `<role_tools>` section that says when to use each one. Some add-ons hold only that section.

| Add-on | Focus |
|--------|-------|
| `PLN.md` | Definition of Done, vertical slices, task sizing, binary checks, dependency graph, a quality bar the plan must pass |
| `TST.md` | Release-build test runs after review, on every target platform, with screenshot evidence attached to the log |
| `QA.md` | Adversarial testing from a clean setup, evidence for every check, edge-case attacks, regression tests, never fixes product code |
| `REV.md` | Diff and caller review in priority order (correctness, security, scope, simplicity, tests), blocker/major/minor findings with `path:line` |
| `PEN.md` | Threat model, dependency and secrets scans, OWASP manual tests, localhost only, proof-of-concept findings with severity |
| `UXD.md` | Flows first, HTML/CSS mockups with every state, 360px and 1280px, accessibility built in, screenshot check, handover spec |
| `VIS.md` | Brand direction, design tokens in CSS with dark mode and checked contrast, SVG assets, a brand sheet and guide |

To add one, write `prompts/roles/<CODE>.md` with a `<role_focus>`, a `<method>` and a `<delivery>` or `<verdict>` section. Check what a worker will get with `swarm worker-prompt <CODE>-01`.

A lean core is enough for most projects: PLN, ARC, DEV, FED, REV, QA, OPS and WRI. For a UI-heavy product, add UXD, VIS and UXW. ORC-01 adds other roles only when a task needs them.

## Layout

```text
swarm/
├── bin/
│   ├── swarm            launcher: start, dashboard, prefix, roster, worker-prompt, worker-flags, install, check
│   └── swarm-log        appends one event to .swarm/events.jsonl
├── plugins/
│   ├── manifest         which plugins each role loads, and who gets computer use and Playwright
│   ├── mcp.json         MCP servers every session gets: tasqx, Context7
│   ├── mcp-playwright.json  Playwright, for the roles with `playwright` in the manifest
│   ├── settings.json    settings every session gets: no claude.ai connectors, no auto-memory, no co-author line
│   └── <plugin>/        vendored plugins (SOURCE names the upstream commit) and the kit's own mobile plugin
├── prompts/
│   ├── ORC-01.md        orchestrator system prompt
│   ├── WORKER.md        shared worker system prompt
│   ├── roles/           per-role add-ons: method, quality bar and <role_tools>
│   └── roster.md        the 33 positions ORC-01 can hire
├── dashboard.html       live view (linked into each project's .swarm/), one file with no build step
├── prices               list prices per million tokens, for swarm cost and swarm budget
├── assets/
│   ├── fonts/           the dashboard's two webfonts (OFL)
│   └── logo/            Swarm logo: adaptive, light- and dark-surface SVGs, PNG fallbacks, icon
├── test/                derivation tests for the dashboard: node --test test/
└── README.md

<your project>/.swarm/
├── events.jsonl         the replay log
├── artifacts/<task>/    screenshots and other evidence the workers attach to events
├── tasqx.json           tasqx export of the project, refreshed by `swarm dashboard`
├── dashboard.html       link back to the kit
└── assets/              link back to the kit's assets (fonts)
```

## Known limits

- Timestamps are to the second. Events within the same second are ordered by their position in the file.
- Very long log lines (about 4KB and up) written by two agents at the same instant could interleave.
- Computer use is switched on per folder in `~/.claude.json`. A Claude session that is running at that moment can write the file back without it. `swarm start` sets it again on every start.
- Every session costs memory: three swarms side by side ran 14 sessions plus builds and browsers. The memory gate and the guard keep a machine usable, but a paused swarm waits. On a small machine, run swarms one after another, or set `swarm config max-agents`.
- The guard stops sessions with SIGSTOP. If the guard is killed with `kill -9`, it cannot resume them: `swarm config` lists the paused swarms, and `swarm guard` started again resumes them once memory allows.
- `swarm release` and the guard find detached processes by their environment. macOS hides the environment of its own binaries (`sleep`, `tail`, `zsh`), so a detached `tail -f` outlives a release; node, cargo, rustc, go and browsers do not.
- Many workers starting at once can trip over npx's shared cache. `swarm install` pre-fetches the pinned MCP packages. If a server still fails, clear its folder in `~/.npm/_npx`.
- Language servers (LSP) are not set up, because none are installed here. To add them, install the binary (for example `typescript-language-server`), then add `typescript-lsp@claude-plugins-official` to a role in `plugins/manifest`.
- A background worker session ends about two minutes after its last reply, and a message sent to an ended session is lost. ORC-01 checks `ListAgents` first and wakes an ended worker with `swarm wake`, which keeps its context. With `SWARM_BG=1` the same holds for ORC-01: a worker that finds it gone wakes it with `swarm wake ORC-01 "<message>"`.
- tasqx runs one clock at a time by default, and every worker shares the same store, so a worker's timer start is refused while another session's clock runs. WORKER.md tells workers to pass `keep: true` then.
- Plugin paths and the kit path must not contain spaces, because `$(swarm worker-flags …)` is split on whitespace.
- Every session runs on your Claude login: `swarm` drops `ANTHROPIC_API_KEY` from what it starts (set `SWARM_API_KEY=1` to keep it, for API billing). A plan's usage limits assume one person's ordinary use, and a swarm runs many sessions at once, so expect to reach them sooner. `swarm cost` shows where the usage goes.
- swarm-hooks' deny rules read the command's words, not a shell parse: they resolve relative paths, `~` and a `cd` before the `rm`, but a path built from a variable or a glob, or a script that deletes files, gets past them. For a real fence, run the swarm in a VM, or set `swarm config sandbox 1`.
