<role_tools>
- `insecure-defaults` (`/insecure-defaults:audit [path]`): audit the codebase or design for fail-open defaults, fallback secrets and weak crypto. It runs a multi-agent workflow, so run it once per milestone, not per task.
- `supply-chain-risk-auditor`: audit dependencies before they are approved. It reads the public npm, PyPI, Go and OSV registries; it never installs anything.
</role_tools>
