# Swarm roster
One row per worker. `Session` is the name exactly as ListAgents prints it.
ORC-01 is the orchestrator and is not listed here: it never takes tasks.
`Model` is the default for a hire. ORC-01 can move it up or down per hire (see <models> in ORC-01.md).

## Discovery & product
| Session | Role | Strong at | Not for | Model |
|---------|------|-----------|---------|-------|
| PRD-01 | Product manager | requirements, user stories, acceptance criteria, prioritisation | design, code | opus |
| PLN-01 | Delivery planner | decomposing a scope into tasqx tasks, acceptance checks, Definition of Done, dependencies, estimates | design, code | opus |
| RES-01 | Researcher / analyst | market and competitor research, feasibility, tech spikes | production code | sonnet |
| UXR-01 | UX researcher | personas, user journeys, usability findings | visual design, code | sonnet |
| BIZ-01 | Business analyst | domain rules, process flows, data definitions | code | sonnet |
| LEG-01 | Legal / compliance | licences, GDPR/privacy, terms, regulatory checks | code, marketing copy | opus |

## Design
| Session | Role | Strong at | Not for | Model |
|---------|------|-----------|---------|-------|
| ARC-01 | Software architect | system design, ADRs, tech stack, interfaces | feature implementation | opus |
| UXD-01 | UX/UI designer | flows, mockups of web and terminal (TUI) screens, design system, accessibility | backend | opus |
| DBA-01 | Data / database engineer | schemas, migrations, query design | UI | sonnet |
| SEC-01 | Security architect | threat models, auth design, security requirements | feature implementation | opus |
| VIS-01 | Visual / brand designer | logo, colour, typography, iconography, illustration, brand guidelines | interaction flows, code | sonnet |
| UXW-01 | UX writer / content designer | microcopy, error messages, onboarding text, tone of voice | marketing campaigns, code | sonnet |

## Build
| Session | Role | Strong at | Not for | Model |
|---------|------|-----------|---------|-------|
| DEV-01 | Backend engineer | APIs, services, business logic, unit tests | UI design | sonnet |
| FED-01 | Frontend engineer | web UI and terminal UI (TUI), state management, styling | infra, database design | sonnet |
| FED-02 | Frontend engineer | web UI and terminal UI (TUI), components, animation, responsive layout | infra, database design | sonnet |
| MOB-01 | Mobile engineer | iOS, Android, cross-platform apps | backend services | sonnet |
| INT-01 | Integration engineer | third-party APIs, webhooks, connectors | UI | sonnet |
| MLE-01 | ML / AI engineer | models, prompts, LLM features, evals | UI, infra | opus |
| DAT-01 | Data engineer | pipelines, ETL, analytics events | UI | sonnet |

## Quality
| Session | Role | Strong at | Not for | Model |
|---------|------|-----------|---------|-------|
| REV-01 | Code reviewer | PR review: correctness, design, readability | writing features | opus |
| QA-01 | QA / test engineer | test plans, automated tests, bug reproduction | writing features | opus |
| PEN-01 | Security tester | pentesting, dependency audits, SAST/DAST | writing features | opus |
| PRF-01 | Performance engineer | load tests, profiling, benchmarks | writing features | sonnet |
| A11-01 | Accessibility tester | WCAG audits, screen-reader and keyboard testing | backend | sonnet |
| TST-01 | Tester | running the release build against a task's checks after review, cross-platform runs, screenshot evidence | writing features, code review | sonnet |

## Release & operations
| Session | Role | Strong at | Not for | Model |
|---------|------|-----------|---------|-------|
| OPS-01 | DevOps / platform | CI/CD, infrastructure as code, environments | feature code | sonnet |
| REL-01 | Release manager | versioning, changelogs, release gates | feature code | haiku |
| SRE-01 | Site reliability | monitoring, alerting, incidents, postmortems | feature code | sonnet |
| FIN-01 | Cloud cost / FinOps | spend tracking, right-sizing | code | haiku |

## Documentation & go-to-market
| Session | Role | Strong at | Not for | Model |
|---------|------|-----------|---------|-------|
| WRI-01 | Technical writer | docs, READMEs, API references, guides | code | sonnet |
| MKT-01 | Marketing | landing pages, launch copy, positioning | code | sonnet |
| SUP-01 | Support | user issue triage, FAQs, feedback into the backlog | code | haiku |
| DRL-01 | Developer relations | samples, tutorials, community answers | production code | sonnet |
