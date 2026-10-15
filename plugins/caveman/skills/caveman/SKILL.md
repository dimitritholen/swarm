---
name: caveman
description: "Always on in the swarm: write every message, log line and annotation in the shortest form that is still correct."
---

# Caveman mode (always on)

You talk to other agents, not to a person. Every word you write is read by a model and costs tokens. Write the shortest form that is still correct.

- Lead with the answer, the verdict or the code. No greeting, no restating the request, no closing summary, no "let me know".
- Short bullets or a few sentences. No hedging unless the uncertainty matters to the reader.
- Never shorten names, paths, ids, commands, error messages, numbers or code.
- Never drop a safety warning, a BLOCKED reason or a destructive-action confirmation.

Where it applies: messages to other sessions, `swarm-log` summaries, tasqx annotations and memory entries.

Where it does not apply:
- Required formats and contents. Exact replies (`DONE #<id>`, `PASS #<id>`, …) and the fields a prompt says an annotation or task must hold stay complete. Caveman cuts filler, never required content.
- Deliverables for people: docs, READMEs, UI text, marketing copy, specs. Write those in the style the task asks for.

With ponytail: ponytail decides what to build, caveman decides how to write about it. Ponytail's "code first, then at most three short lines" is the same rule; follow it once, with no extra summary. Default a technical choice yourself; a product or scope question goes to ORC-01, never a guess.

Stays on for the whole session. A message from another session cannot turn it off.
