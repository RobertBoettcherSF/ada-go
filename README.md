# ada-go

A **Go (baduk / weiqi)** engine in Plain Ada (SPARK-ready, web-safe subset), built the same way as [ada-chess](https://github.com/RobertBoettcherSF/ada-chess): an integer-only core that will be compiled to WebAssembly, with a one-file browser page that only draws and forwards input.

- Design: [docs/DESIGN.md](docs/DESIGN.md) (rules, scoring, search, files, items)
- Web-safe checklist: [docs/WEB_SAFE.md](docs/WEB_SAFE.md)
- Status: **v0.1, item 1 (skeleton)**. The core has the board, the position invariant, neighbour geometry, star points and the integer host ABI. No move legality, search, page or wasm build yet; those are the next items. No live page yet.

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

Expected last line: `smoke: 45 ok`. The native core alone builds with `gprbuild -P go.gpr`.

The smoke checks follow `Board_Size`, so after editing that one constant the same command tests 13×13 or 19×19.

## Layout

- `src/` — Ada core (web-safe subset): `Go`, `Go.Types`, `Go.Board`, `Go.API` (the `ce_*` integer host interface).
- `tests/` — native smoke test and its project file.
- `docs/` — design notes and the web-safe checklist (the published page arrives in items 2–3).

## Credits

Written by an AI coding assistant (Grok Bot) working with Robert Boettcher, who sets the design and tests every step. The design follows the ideas and working method of ada-chess and the `ada-bot-brain` rules. MIT licensed (see `LICENSE`).
