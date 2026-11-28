# ada-go

A **Go (baduk / weiqi)** engine in Plain Ada (SPARK-ready, web-safe subset), built the same way as [ada-chess](https://github.com/RobertBoettcherSF/ada-chess): an integer-only core that will be compiled to WebAssembly, with a one-file browser page that only draws and forwards input.

- Design: [docs/DESIGN.md](docs/DESIGN.md) (rules, scoring, search, files, items)
- Web-safe checklist: [docs/WEB_SAFE.md](docs/WEB_SAFE.md)
- Status: **v0.2, item 2 (shell page and wasm build)**. The core has the board, the position invariant, neighbour geometry, star points, clocks, komi and the integer host ABI; `build.sh` compiles it to WebAssembly and embeds it in one HTML page that draws the board (tan wood, thin black lines, star points, coordinates, last-move mark), the clocks, Auto Black/White toggles, NEW, a Seed field, Debug and Report, with en-GB / de / es / fr. No move legality, search or game play yet (the next items). The page is not published yet (Pages comes in item 3).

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

The smoke checks follow `Board_Size`, so after editing that one constant the same command tests 13×13 or 19×19. Expected last line: `smoke: 62 ok`.

WebAssembly page (needs AdaWebPack 24 at `~/toolchains/adawebpack-24`, or set `ADAWEBPACK`, plus `wasm-ld`; the script never downloads anything):

```
./build.sh
```

This writes `docs/index.html` (one self-contained file) and `docs/version.txt` with the same stamp `vMAJOR.MINOR bYYYYMMDD-HHMM <commit>` (Berlin time; a trailing `+` means tracked sources differ from the commit). Wasm: 1 MiB stack, 16 MiB initial memory, and the build fails if the module imports anything but the runtime's last-chance handler.

Browser smoke (bot-side; Python Playwright with Chromium; run after `./build.sh`; loads the page from `file://` and from a local server, checks the wasm, the stamp, the 9×9 board with five star points, the controls and a report, and saves screenshots to `../shots/`):

```
python3 tools/smoke_web.py
```

Expected last line: `web smoke: 91 checks, 0 failed`.

## Layout

- `src/` — Ada core (web-safe subset): `Go`, `Go.Types`, `Go.Board`, `Go.API` (the `ce_*` integer host interface).
- `tests/` — native smoke test and its project file.
- `web/template.html` — the JavaScript host: draws, forwards input, writes the report file. All game facts come from the `ce_*` calls.
- `tools/` — `embed.py` (inlines the wasm), `smoke_web.py` (browser smoke).
- `build.sh` — wasm build to `docs/index.html` + `docs/version.txt`.
- `docs/` — design notes and the web-safe checklist; the built page and `version.txt` are published in item 3.

Press **F9** (or the **Report** button) for a `poncelet-report` v1 JSON file to send back with bug reports.

## Credits

Written by an AI coding assistant (Grok Bot) working with Robert Boettcher, who sets the design and tests every step. The design follows the ideas and working method of ada-chess and the `ada-bot-brain` rules. MIT licensed (see `LICENSE`).
