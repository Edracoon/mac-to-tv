# mac-to-tv

Local web UI, served by a Mac, to control a TV on the local network and play videos on it. Start with `README.md`, then `docs/how-it-works.md`
(what it does, how it is laid out) and `CONTRIBUTING.md` (how TV support is added).

## The address is the state

A page and its address say what is shown: a choice the user makes on a page (view, filters, movie, source, sound
track, subtitles, what the player plays) goes into the address, and a reload or a copied link brings it back. See
"The address holds the state of the catalog" and "The player's address" in `docs/how-it-works.md`.

## Checking UI changes

Use cmux browser to check UI changes in the browser pane.

## Agent skills

### Issue tracker

Issues live in GitHub Issues for `Edracoon/mac-to-tv`, via the `gh` CLI. See `docs/agents/issue-tracker.md`.

### Triage labels

Default vocabulary: `needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: one `GLOSSARY.md` and `docs/adr/` at the repo root, created when first needed. See `docs/agents/domain.md`.
