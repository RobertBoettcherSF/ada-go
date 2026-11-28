#!/bin/sh
# Builds the Ada core to WebAssembly (AdaWebPack 24, D-006, D-027) and
# embeds it into one self-contained page: docs/index.html + docs/version.txt
# (D-005). Never downloads a toolchain (D-016): if AdaWebPack is missing this
# stops with a message; fetching it is a separate step Robert must agree to.
set -e
cd "$(dirname "$0")"
ADAWEBPACK=${ADAWEBPACK:-$HOME/toolchains/adawebpack-24}
CC=$ADAWEBPACK/usr/bin/llvm-gcc
RTS=$ADAWEBPACK/usr/lib/rts-native
if [ ! -x "$CC" ]; then
  echo "AdaWebPack not found at $ADAWEBPACK (set ADAWEBPACK; installing it needs Robert's agreement, D-016)"
  exit 1
fi
LD=$(command -v wasm-ld || ls /usr/bin/wasm-ld-* 2>/dev/null | tail -1 || true)
if [ -z "$LD" ]; then
  echo "wasm-ld not found (install the lld package)"
  exit 1
fi
export LD_LIBRARY_PATH="$ADAWEBPACK/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"

# Stamp (D-005): vMAJOR.MINOR bYYYYMMDD-HHMM <short-sha>, Berlin time,
# trailing + when tracked sources differ from HEAD (built page excluded).
MAJOR=$(sed -n 's/.*Version_Major : constant := \([0-9]*\);.*/\1/p' src/go.ads)
MINOR=$(sed -n 's/.*Version_Minor : constant := \([0-9]*\);.*/\1/p' src/go.ads)
SHA=$(git rev-parse --short=7 HEAD 2>/dev/null || echo nogit)
DIRTY=""
if [ "$SHA" != nogit ] && [ -n "$(git status --porcelain --untracked-files=no -- . ':!docs/index.html' ':!docs/version.txt')" ]; then
  DIRTY="+"
fi
STAMP="v$MAJOR.$MINOR b$(TZ=Europe/Berlin date +%Y%m%d-%H%M) $SHA$DIRTY"

rm -rf obj/wasm
mkdir -p obj/wasm docs
cd obj/wasm
FLAGS="-c --target=wasm32 -O2 -gnat2022 -gnatwa -gnatwe -gnatw.X -gnatp --RTS=$RTS"
for F in ../../src/go.ads ../../src/go-types.ads ../../src/go-board.adb \
         ../../src/go-rules.adb ../../src/go-random.adb ../../src/go-score.adb \
         ../../src/go-game.adb ../../src/go-search.adb ../../src/go-fitness.adb ../../src/go-api.adb; do
  "$CC" $FLAGS -I../../src "$F"
done
# memcpy / memmove / memset / memcmp from the AdaWebPack runtime
ar x "$RTS/adalib/libgnat.a" s-memcop.o s-memmov.o s-memset.o s-memcom.o
EXPORTS="ce_version ce_init ce_new_game ce_seed ce_set_size ce_board_size ce_stone_at \
ce_side_to_move ce_stones ce_star_count ce_star_point ce_komi_x10 \
ce_clock ce_last_move ce_play ce_pass ce_answer ce_is_legal \
ce_liberties ce_ko_point ce_passes ce_captures ce_set_auto ce_auto \
ce_set_debug ce_debug ce_toggle_run ce_running ce_tick ce_status \
ce_winner ce_take_end ce_resign_side ce_resign ce_plies ce_max_plies \
ce_view_ply ce_nav ce_nav_to ce_ply_move ce_ply_auto ce_ply_ms \
ce_ply_choices ce_ply_captured \
ce_auto_steps ce_hash_hi ce_hash_lo \
ce_ply_visits ce_ply_win ce_score_x10 ce_area ce_think_pending ce_think_playouts \
ce_think_budget_ms ce_playouts ce_engine_play ce_set_external ce_set_playouts \
ce_search_begin ce_search_run ce_search_best ce_search_win ce_search_nodes \
ce_search_cands ce_search_cand_move ce_search_cand_visits ce_search_cand_win \
ce_search_cand_fit ce_fit_of ce_best_fit ce_set_fast ce_fast ce_set_fit_greedy ce_fit_greedy"
set --
for E in $EXPORTS; do set -- "$@" "--export=$E"; done
"$LD" --no-entry --allow-undefined --strip-all "$@" \
  -z stack-size=1048576 --initial-memory=16777216 \
  -o go.wasm ./*.o
cd ../..
# Every Ada symbol must be linked in: the only import allowed is the
# runtime's last-chance handler (a missing unit would otherwise link as an
# import thanks to --allow-undefined).
if command -v node >/dev/null; then
  node -e 'const m = new WebAssembly.Module(require("fs").readFileSync(process.argv[1]));
    const bad = WebAssembly.Module.imports(m).filter((i) => i.name !== "__gnat_put_exception");
    if (bad.length) { console.error("unexpected wasm imports:", bad.map((i) => i.name).join(" ")); process.exit(1); }' obj/wasm/go.wasm
fi
python3 tools/embed.py obj/wasm/go.wasm web/template.html docs/index.html "$STAMP"
printf '%s\n' "$STAMP" > docs/version.txt
echo "Built docs/index.html: $STAMP ($(wc -c < obj/wasm/go.wasm) bytes of WebAssembly)"
