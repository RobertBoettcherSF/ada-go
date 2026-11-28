# ada-go

A **Go (baduk / weiqi)** engine in Plain Ada (SPARK-ready, web-safe subset), built the same way as [ada-chess](https://github.com/RobertBoettcherSF/ada-chess): an integer-only core that will be compiled to WebAssembly, with a one-file browser page that only draws and forwards input.

- Design: [docs/DESIGN.md](docs/DESIGN.md) (rules, scoring, search, files, items)
- Web-safe checklist: [docs/WEB_SAFE.md](docs/WEB_SAFE.md)
- Play it: <https://robertboettchersf.github.io/ada-go/>
- Status: **v0.3, item 4 (legal play)**. The Ada core plays legal Go on 9×9: liberties (shared ones count once), captures, suicide refused unless it captures, simple ko, passes (two end play), 10-minute sudden-death clocks with flag fall, resignation, replay, and a seeded random Auto for either side. The page uses the ada-chess v0.10 layout: clocks top right, a Black–White scoresheet, an engine box, replay plus Pass and Resign under the board, and the EXIT / NEW / Seed / BOARD / Auto / Debug / Report / Sound bar. Not yet: area scoring after two passes (item 7), 19×19 at run time (item 5), positional superko (item 6), search (item 8).

Rules chosen with Robert: Black first, Chinese (area) scoring with a komi setting (6.5 on 9×9), simple ko first and positional superko soon after, suicide illegal unless it captures, 10 minutes each sudden death. Starts on **9×9**; the standard **19×19** follows right after legal play. The board size is the single constant `Board_Size` in `src/go-types.ads`.

## Build and test

Native smoke test (GNAT 12.3 or 14 and gprbuild on the PATH; contracts on, warnings are errors):

```
./test.sh
```

On a machine that keeps GNAT 12.3 under `~/toolchains` (as the bot's box does), pass its config:

```
./test.sh --config=$HOME/toolchains/gnat-12.3/gnat12.cgpr
```

The native core alone builds with `gprbuild -P go.gpr`.

The smoke checks follow `Board_Size`, so after editing that one constant the same command tests 13×13 or 19×19. It prints the named rules suite (`rules/liberties`, `rules/capture`, `rules/suicide`, `rules/ko`, `rules/pass`, `rules/game`). Expected last line: `smoke: 141 ok`.

WebAssembly page (needs AdaWebPack 24 at `~/toolchains/adawebpack-24`, or set `ADAWEBPACK`, plus `wasm-ld`; the script never downloads anything):

```
./build.sh
```

This writes `docs/index.html` (one self-contained file) and `docs/version.txt` with the same stamp `vMAJOR.MINOR bYYYYMMDD-HHMM <commit>` (Berlin time; a trailing `+` means tracked sources differ from the commit). Wasm: 1 MiB stack, 16 MiB initial memory, and the build fails if the module imports anything but the runtime's last-chance handler.

Browser smoke (bot-side; Python Playwright with Chromium; run after `./build.sh`; loads the page from `file://` and from a local server, checks the wasm, the stamp, the board, the chess-style layout, legal play with real clicks (capture, ko and suicide refusals, two passes, replay, resign, flag fall), an Auto game to its end and the report with SGF, and saves screenshots to `../shots/`):

```
python3 tools/smoke_web.py
```

Expected last line: `web smoke: 207 checks, 0 failed`.

## Layout

- `src/` — Ada core (web-safe subset): `Go`, `Go.Types`, `Go.Board`, `Go.Rules` (liberties, captures, ko, suicide, pass), `Go.Random` (SplitMix64), `Go.Game` (move list, clocks, Auto, replay, end of play), `Go.API` (the `ce_*` integer host interface).
- `tests/` — native smoke test and its project file.
- `web/template.html` — the JavaScript host: draws, forwards input, writes the report file. All game facts come from the `ce_*` calls.
- `tools/` — `embed.py` (inlines the wasm), `smoke_web.py` (browser smoke).
- `build.sh` — wasm build to `docs/index.html` + `docs/version.txt`.
- `docs/` — design notes, the web-safe checklist, and the published page `index.html` with `version.txt` (GitHub Pages).

Press **F9** (or the **Report** button) for a `poncelet-report` v1 JSON file to send back with bug reports; it carries the game as SGF.

## Credits

Written by an AI coding assistant (Grok Bot) working with Robert Boettcher, who sets the design and tests every step. The design follows the ideas and working method of ada-chess and the `ada-bot-brain` rules. MIT licensed (see `LICENSE`).
