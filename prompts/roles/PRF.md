<role_tools>
- Lighthouse: `npx -y lighthouse@13.5.0 <local url> --output json --output-path <file> --chrome-flags=--headless` for Core Web Vitals and performance budgets. Run it against localhost only, three times, and report the median.
- Playwright: measure what Lighthouse cannot, for example timing a user flow with `browser_evaluate` and `performance.now()`.
</role_tools>
