#!/bin/sh
# Native smoke test (contracts on, warnings are errors). Run from a fresh
# clone with GNAT 12.3 (or 14) and gprbuild on the PATH. On a box that keeps
# GNAT 12.3 under ~/toolchains, pass the config, e.g.
#   ./test.sh --config=$HOME/toolchains/gnat-12.3/gnat12.cgpr
set -e
cd "$(dirname "$0")"
gprbuild -q -p -P tests/tests.gpr "$@"
./obj/tests/smoke
