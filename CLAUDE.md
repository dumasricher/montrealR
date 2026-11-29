# montrealR

An R wrapper for accessing City of Montreal's Open Data (Données ouvertes).

## Agent skills

### Issue tracker

Issues live in GitHub Issues for `dumasricher/montrealR`, managed with the `gh` CLI. See `docs/agents/issue-tracker.md`.

### Triage labels

Uses the five default labels: `needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: one `GLOSSARY.md` and `docs/adr/` at the repo root. See `docs/agents/domain.md`.

## Checks

Run tests with `Rscript -e 'testthat::test_local()'`; `testthat::test_dir()` silently skips the live Portal tests. devtools isn't installed. CI (`.github/workflows/`) also runs `R CMD check` and `lintr::lint_package()`.
