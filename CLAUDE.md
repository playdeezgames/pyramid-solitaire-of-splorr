# CLAUDE.md

**Pyramid Solitaire of SPLORR!!**: clear a pyramid of cards in pairs that make 13. Odin compiled to `js_wasm32`, a DOM page (no canvas).

`DESIGN.md` says what the user decided and what the agent filled in. The vault at `/home/yermom/git/bok-of-splorr/splorr/` holds the standing rules for all SPLORR!! games; read its `Home.md` first. The game note is `Games/Pyramid Solitaire of SPLORR!!.md`.

## Commands

```bash
tools/test.sh            # rules, solver and screens natively, then the wasm build
tools/build.sh [--size]  # wasm build into build/web
tools/serve.sh           # build and serve on http://localhost:${PORT:-8000}/
tools/pages.sh           # tests, size build, copy into docs/ for GitHub Pages; never commits or pushes
```

## Architecture (package `pyramid_solitaire` in `odin/`)

- `rules.odin`: the pure game. A place is 0 to 27 in the pyramid, row by row from the top, then 28 to 51 in the pile. Moves are kept, and taking back plays them again without the last.
- `solver.odin`: whether a deal can be won. `deal` uses it. `measure_test.odin` counts winnable deals, only with `-define:MEASURE=true`.
- `screens.odin`: the view model (`make_view`, `click`) and all wording.
- `web.odin` (`#+build js`): hands the view to the page and saves after every click as raw bytes. **Raise `VERSION` whenever `Game` changes.**
- `web/index.html`: `KIND`, `RANK`, `NOISE` and the action numbers must match `screens.odin`; `the_page_tables_match` pins them. A card is suit * 13 + rank, ace first, suits in the order spades, hearts, diamonds, clubs.

## Rules

- On GitHub Pages since December 26, 2026: https://playdeezgames.github.io/pyramid-solitaire-of-splorr/ (public repo, `main` `/docs`). To update it run `tools/pages.sh`, commit `docs/` and push, on the user's word. No itch.io page yet; first release booked February 16, 2027 (Coxswain 115).
- Never `git push` or ship unless the user says so.
- In page copy it is a "Metaphor", never a "Game".
