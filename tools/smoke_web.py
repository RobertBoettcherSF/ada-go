#!/usr/bin/env python3
"""Web smoke (bot-side): loads the built docs/index.html headless in Chromium,
once from file:// and once from a local http server. Checks the wasm and the
stamp, the board sizes, the ada-chess layout (clocks, scoresheet, engine box,
nav, command bar), legal play with real clicks (capture, ko refusal, suicide
refusal, superko, two passes scored, replay, resign, flag fall), the MCTS
search in its Web Worker (thinking line, think setting, page fallback), a
Debug game to its scored end, the two game files (end and Pause), Robert's
v0.4 game scored, and the F9 report with the game as SGF.

Usage: python3 tools/smoke_web.py [shots-dir]      (default: shots/ beside the repo)
Needs Python Playwright with Chromium. Build first: ./build.sh
"""
import http.server
import json
import os
import re
import socketserver
import sys
import threading
import time
from datetime import datetime
from pathlib import Path
from zoneinfo import ZoneInfo

from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parent.parent
DOCS = ROOT / "docs"
SHOTS = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT.parent / "shots"
SHOTS.mkdir(parents=True, exist_ok=True)

checks = fails = 0


def check(cond, name):
    global checks, fails
    checks += 1
    if not cond:
        fails += 1
        print("FAIL:", name)


def serve():
    class Quiet(http.server.SimpleHTTPRequestHandler):
        def __init__(self, *a, **k):
            super().__init__(*a, directory=str(DOCS), **k)

        def log_message(self, *a):
            pass

    srv = socketserver.TCPServer(("127.0.0.1", 0), Quiet)
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    return srv


sgf_by_run = {}
sizes_seen = {}
timings = {}
ROBERT = (ROOT / 'tests' / 'games' / 'v0.3-robert-216.txt').read_text().strip()
ROBERT4 = (ROOT / 'tests' / 'games' / 'v0.4-robert-542.txt').read_text().strip()


def run(pw, url, label, first):
    b = pw.chromium.launch()
    ctx = b.new_context(viewport={"width": 1100, "height": 800}, accept_downloads=True)
    page = ctx.new_page()
    downloads = []
    page.on("download", lambda d: downloads.append((time.time(), d)))
    problems = []
    page.on("console", lambda m: problems.append(m.text) if m.type == "error" else None)
    page.on("pageerror", lambda e: problems.append(str(e)))
    page.goto(url)
    page.wait_for_function("window.adaGo && window.adaGo.ready", timeout=10000)
    p = label + ": "
    ev = page.evaluate
    N = 9
    pt = lambda c, r: r * N + c

    def click_pt(q):
        xy = ev("(q) => adaGo.pointXY(q)", q)
        page.mouse.click(xy["x"], xy["y"])

    def play_all(moves):
        for c, r in moves:
            click_pt(pt(c, r))

    def humans():
        for box in ("#autoW", "#autoB"):
            if page.is_checked(box):
                page.click(box)

    def new_game(seed=None):
        if seed:
            page.fill("#seedIn", str(seed))
        page.click("#btnNew")

    def stars_at():
        n = int(page.get_attribute("#board", "data-size"))
        cs = ev("[...document.querySelectorAll('#board .star')].map(e => [+e.getAttribute('cx'), +e.getAttribute('cy')])")
        return sorted(((x - 52) // 40, n - 1 - (y - 52) // 40) for x, y in cs)

    # wasm and stamp
    stamp = page.inner_text("#stamp")
    want = (DOCS / "version.txt").read_text().strip()
    check(ev("adaGo.wasmBytes") > 500, p + "wasm module loaded")
    check(ev("typeof adaGo.exports().ce_search_run") == "function" and ev("typeof adaGo.exports().ce_score_x10") == "function", p + "ce_* exports present (search, score)")
    page.wait_for_function("adaGo.engineMode() !== 'starting'", timeout=10000)
    check(ev("adaGo.engineMode()") == "worker", p + "MCTS runs in a Web Worker (%s)" % ev("adaGo.engineMode()"))
    m = re.fullmatch(r"v(\d+)\.(\d+) b(\d{8})-(\d{4}) ([0-9a-f]{7}|nogit)\+?", stamp)
    check(m is not None, p + "stamp format vMAJOR.MINOR bYYYYMMDD-HHMM sha: " + stamp)
    check(stamp == want, p + "stamp equals docs/version.txt")
    check(ev("adaGo.stamp") == stamp, p + "stamp in the script equals the one shown")
    if m:
        check(ev("adaGo.exports().ce_version()") == int(m[1]) * 1000 + int(m[2]), p + "ce_version matches the stamp")
        check((int(m[1]), int(m[2])) == (0, 6), p + "version 0.6")
        built = datetime.strptime(m[3] + m[4], "%Y%m%d%H%M")
        now = datetime.now(ZoneInfo("Europe/Berlin")).replace(tzinfo=None)
        check(abs((now - built).total_seconds()) < 6 * 3600, p + "stamp time is Berlin time of today")

    # the default board: 19x19
    check(page.get_attribute("#board", "data-size") == "19" and page.input_value("#sizeSel") == "19", p + "default 19x19, selector shows 19")
    check(page.locator("#board .ln.h").count() == 19 and page.locator("#board .ln.v").count() == 19, p + "19 + 19 grid lines")
    check(stars_at() == sorted([(3, 3), (15, 3), (3, 15), (15, 15), (9, 9), (3, 9), (15, 9), (9, 3), (9, 15)]), p + "nine star points on the 4th/10th/16th lines")
    cx = ev("[...document.querySelectorAll('#board .coord.top')].map(e => e.textContent).join('')")
    check(cx == "ABCDEFGHJKLMNOPQRST", p + "columns A-T without I")
    check("komi 7.5" in page.inner_text("#stFen") and "19\u00d719" in page.inner_text("#stFen"), p + "19x19 komi 7.5 in the status line")
    check(page.eval_on_selector("#board .bg", "e => getComputedStyle(e).fill") == "rgb(210, 170, 110)", p + "board colour #D2AA6E")
    box = ev("(() => { const r = document.getElementById('board').getBoundingClientRect(); return [r.width, r.height]; })()")
    check(abs(box[0] - box[1]) < 1 and box[0] >= 545, p + "board is square and bigger at 1100x800 (%d px, v0.3: 540)" % box[0])
    fs = ev("(() => { const t = document.querySelector('#board .coord'); const r = t.getBoundingClientRect(); return r.height; })()")
    check(fs >= 9, p + "coordinates readable at 19x19 (%.1f px)" % fs)
    check(page.eval_on_selector("#boardwrap", "e => getComputedStyle(e).backgroundColor") == "rgb(212, 208, 200)", p + "board in the grey chess frame")

    # layout as ada-chess v0.10
    check(page.inner_text("#clkB") == "0:10:00" and page.inner_text("#clkW") == "0:10:00", p + "clocks 0:10:00")
    check(ev("[...document.getElementById('clocks').children].map(e => e.id).join(',')") == "indB,clkB,clkW,indW", p + "clock order: Black, White with side squares")
    hd = page.inner_text("#moves .hd")
    check("Black \u2013 White" in hd and "Limit: 10 min" in hd, p + "scoresheet header")
    check(page.inner_text("#engName") == "ada-go 0.6", p + "engine name row 'ada-go 0.6'")
    check("MCTS" in page.inner_text("#engInfo"), p + "thinking panel describes MCTS")
    check(page.is_visible("#thinkSel") and page.input_value("#thinkSel") == "1000", p + "Think setting (playouts per move): " + page.input_value("#thinkSel"))
    check(ev("[...document.querySelectorAll('#nav button')].map(e => e.id).join(',')") == "navStart,navBack,navPlay,navFwd,navEnd,btnPass,btnResign", p + "nav: |< < play > >| Pass Resign")
    bar = page.inner_text("#bar")
    for word in ("EXIT", "NEW", "Seed", "Size", "BOARD", "Auto White", "Auto Black", "Debug", "Report", "Sound on"):
        check(word in bar, p + "bar has " + word)
    check(page.locator(".flag").count() == 4, p + "four language flags")

    def geometry():
        return ev("""(() => { const r = (id) => document.getElementById(id).getBoundingClientRect();
            return { board: r('boardwrap'), clocks: r('clocks'), nav: r('nav'), status: r('status'), bar: r('bar'), moves: r('moves'), engine: r('engine'), foot: r('foot') }; })()""")
    g = geometry()
    check(g["clocks"]["left"] > g["board"]["right"] and abs(g["clocks"]["top"] - g["board"]["top"]) < 20, p + "clocks top right")
    check(g["moves"]["top"] > g["clocks"]["bottom"] and g["engine"]["top"] > g["moves"]["bottom"], p + "scoresheet under clocks, engine under scoresheet")
    check(g["nav"]["top"] >= g["board"]["bottom"] and g["status"]["top"] >= g["nav"]["bottom"], p + "nav and status under the board")
    check(g["bar"]["top"] >= g["status"]["bottom"] - 1 and g["foot"]["top"] >= g["bar"]["bottom"], p + "command bar at the bottom, stamp under the page")
    check(g["foot"]["bottom"] <= 800 + 1, p + "whole page fits 1100x800 without scrolling (bottom %d)" % g["foot"]["bottom"])
    pink = ev("""(() => [...document.querySelectorAll('body *')].filter(e => {
        const c = getComputedStyle(e).backgroundColor.match(/\\d+/g); if (!c) return false;
        const [r, g, b] = c.map(Number); return r > 200 && b > 140 && g < 130 && (c[3] === undefined || +c[3] !== 0); }).length)()""")
    check(pink == 0, p + "no pink anywhere")
    check(ev("document.documentElement.scrollWidth <= window.innerWidth"), p + "no horizontal overflow at 1100 px")
    page.set_viewport_size({"width": 1920, "height": 1080})
    page.wait_for_timeout(100)
    g2 = geometry()
    bw = g2["board"]["right"] - g2["board"]["left"]
    check(bw >= 830 and g2["clocks"]["left"] > g2["board"]["right"] and g2["foot"]["bottom"] <= 1081, p + "1920x1080: board %d px, chess layout kept, no scrolling" % bw)
    sizes_seen[label] = (box[0], bw)
    page.set_viewport_size({"width": 1100, "height": 800})

    # size selector
    page.select_option("#sizeSel", "13")
    check(page.get_attribute("#board", "data-size") == "13" and page.locator("#board .star").count() == 9
          and "komi 7.5" in page.inner_text("#stFen") and ev("adaGo.exports().ce_board_size()") == 13, p + "size 13: 13x13, 9 stars, komi 7.5")
    page.select_option("#sizeSel", "9")
    check(page.get_attribute("#board", "data-size") == "9" and stars_at() == sorted([(2, 2), (6, 2), (2, 6), (6, 6), (4, 4)])
          and "komi 6.5" in page.inner_text("#stFen"), p + "size 9: 9x9, 5 stars on C3 G3 C7 G7 E5, komi 6.5")
    check(ev("localStorage.getItem('ada-go.size')") in (None, "9"), p + "size remembered (or storage unavailable)")

    # seeds and NEW
    check(ev("adaGo.exports().ce_seed()") == ev("adaGo.seed()"), p + "seed in the core equals the page's seed")
    new_game(12345)
    check(ev("adaGo.exports().ce_seed()") == 12345 and page.input_value("#seedIn") == "" and ev("adaGo.exports().ce_board_size()") == 9, p + "typed seed used by NEW, size kept")

    # legal play with real clicks: capture
    humans()
    check(ev("adaGo.exports().ce_auto(0) + adaGo.exports().ce_auto(1)") == 0, p + "Auto off for both sides")
    new_game(101)
    play_all([(3, 4), (4, 4), (5, 4), (0, 8), (4, 3), (8, 8)])
    check(ev("adaGo.exports().ce_plies()") == 6 and page.locator("#board .stone.b:not(#ghost)").count() == 3, p + "six clicks, six stones")
    check(ev("adaGo.exports().ce_running()") == 1, p + "a click starts the clocks")
    check(page.inner_text("#moveBody td.mv >> nth=0") == "D5" and page.inner_text("#moveBody td.mv >> nth=1") == "E5", p + "scoresheet: D5, E5")
    click_pt(pt(4, 5))
    check(ev("adaGo.exports().ce_stone_at(%d)" % pt(4, 4)) == 0 and ev("adaGo.exports().ce_captures(0)") == 1, p + "capture: E5 removed, Black has 1 prisoner")
    check("B 1" in page.inner_text("#stFen"), p + "prisoners shown")
    check(page.locator("#board .last.on-b").count() == 1, p + "last-move ring on E6")
    page.wait_for_timeout(1200)
    check(ev("adaGo.exports().ce_clock(1)") < 599000 and ev("adaGo.exports().ce_clock(0)") > 595000, p + "White's clock ticks while White thinks")
    click_pt(pt(4, 5))
    check(ev("adaGo.exports().ce_plies()") == 7 and "taken" in page.inner_text("#stText"), p + "occupied point refused with a note")

    # ko
    new_game(102)
    play_all([(3, 4), (5, 5), (4, 5), (5, 3), (4, 3), (6, 4), (0, 8), (4, 4), (5, 4)])
    check(ev("adaGo.exports().ce_ply_captured(9)") == 1 and ev("adaGo.exports().ce_ko_point()") == pt(4, 4), p + "ko: Black takes, E5 barred")
    check(page.locator("#board .ko").count() == 1, p + "ko point marked on the board")
    click_pt(pt(4, 4))
    check(ev("adaGo.exports().ce_plies()") == 9 and ev("adaGo.exports().ce_answer()") == 2 and "Ko" in page.inner_text("#stText"), p + "ko: immediate retake refused")
    play_all([(8, 8), (8, 0), (4, 4)])
    check(ev("adaGo.exports().ce_plies()") == 12 and ev("adaGo.exports().ce_stone_at(%d)" % pt(5, 4)) == 0, p + "ko: retake allowed after a move elsewhere")

    # suicide
    new_game(103)
    play_all([(1, 0), (8, 8), (0, 1), (0, 0)])
    check(ev("adaGo.exports().ce_plies()") == 3 and ev("adaGo.exports().ce_answer()") == 3 and "Suicide" in page.inner_text("#stText"), p + "suicide refused")
    check(ev("adaGo.exports().ce_is_legal(0)") == 0 and ev("adaGo.exports().ce_is_legal(40)") == 1, p + "ce_is_legal agrees")

    # replay
    page.click("#navStart")
    check(ev("adaGo.exports().ce_view_ply()") == 0 and page.locator("#board .stone:not(#ghost)").count() == 0, p + "replay |<: empty board")
    check(page.is_disabled("#navBack") and page.is_enabled("#navFwd"), p + "replay buttons enable/disable")
    page.click("#navFwd")
    check(ev("adaGo.exports().ce_view_ply()") == 1 and "Viewing move 1 of 3" in page.inner_text("#stText"), p + "replay >: move 1 of 3")
    click_pt(pt(5, 5))
    check(ev("adaGo.exports().ce_plies()") == 3 and ev("adaGo.exports().ce_answer()") == 6, p + "no play while viewing an earlier move")
    page.click("#moveBody td.mv[data-ply='2']")
    check(ev("adaGo.exports().ce_view_ply()") == 2 and page.locator("#moveBody td.mv.cur").count() == 1, p + "click on the scoresheet jumps there")
    page.click("#navEnd")
    check(ev("adaGo.exports().ce_view_ply()") == 3, p + "replay >|")

    # two passes
    page.click("#btnPass")
    page.click("#btnPass")
    check(ev("adaGo.exports().ce_status()") == 1 and ev("adaGo.exports().ce_plies()") == 5, p + "pass x2 ends play")
    check("Both passed" in page.inner_text("#moveResult") and ev("adaGo.exports().ce_ply_move(5)") == -1, p + "result row: both passed")
    check("White wins by 4.5" in page.inner_text("#moveResult") and "W+4.5" in page.inner_text("#stText") and ev("adaGo.result()") == "W+4.5"
          and ev("adaGo.exports().ce_winner()") == 1, p + "two passes scored: B 3 - W 1 - komi 6.5 = W+4.5")
    check(page.is_disabled("#btnPass") and page.is_disabled("#navPlay"), p + "Pass and play disabled after the end")
    check("pass" in page.inner_text("#moveBody td.mv[data-ply='4']"), p + "pass on the scoresheet")
    check(any(e["kind"] == "game_over" for e in ev("adaGo.events()")), p + "game_over event")

    # resign
    new_game(104)
    click_pt(pt(2, 2))
    page.click("#btnResign")
    check(page.is_visible("#mResign") and "White" in page.inner_text("#rsAsk"), p + "resign asks first (White to move)")
    page.click("#rsYes")
    check(ev("adaGo.exports().ce_status()") == 5 and "B+R" in page.inner_text("#moveResult"), p + "White resigns: B+R")

    # flag fall
    new_game(105)
    page.click("#navPlay")
    check(ev("adaGo.exports().ce_running()") == 1, p + "play button starts the clocks")
    ev("() => { for (let i = 0; i < 11; i++) adaGo.exports().ce_tick(60000); adaGo.afterChange(); }")
    check(ev("adaGo.exports().ce_status()") == 2 and "W+T" in page.inner_text("#moveResult") and page.inner_text("#clkB") == "0:00:00", p + "flag fall loses: W+T")

    # BOARD, Sound, EXIT, languages
    a1 = ev("adaGo.pointXY(0)"); j9 = ev("adaGo.pointXY(80)")
    page.click("#btnBoard"); page.wait_for_timeout(250)
    a1f = ev("adaGo.pointXY(0)")
    check(page.get_attribute("#board", "data-flipped") == "true" and a1f["x"] > j9["x"] - 1 and a1f["y"] < a1["y"], p + "BOARD turns the board")
    page.click("#btnBoard"); page.wait_for_timeout(250)
    page.click("#btnSound")
    check(page.inner_text("#btnSound") == "Sound off", p + "Sound toggles")
    page.click("#btnSound")
    for code, new_label, black in (("de", "NEU", "Schwarz"), ("es", "NUEVA", "Negras"), ("fr", "NOUVELLE", "Noir"), ("en-GB", "NEW", "Black")):
        page.click(f'.flag[data-lang="{code}"]')
        check(page.get_attribute("html", "lang") == code and page.inner_text("#btnNew") == new_label
              and black in page.inner_text("#moves .hd"), p + "language " + code)
    page.click("#btnExit")
    page.click("#cfYes")
    check("Session ended" in page.inner_text("#stText") and page.is_disabled("#navPlay"), p + "EXIT ends the session")

    # positional superko by clicks: Robert's v0.3 game (it never ended)
    new_game(241619634)
    humans()
    moves = [m for m in ROBERT.split(";") if m]
    for i, mv in enumerate(moves[:101]):
        sq = mv[2:-1]
        if sq == "":
            page.click("#btnPass")
        else:
            click_pt(pt(ord(sq[0]) - 97, 8 - (ord(sq[1]) - 97)))
    check(ev("adaGo.exports().ce_plies()") == 101 and ev("adaGo.exports().ce_status()") == 0, p + "Robert's v0.3 game: 101 plies by clicks")
    sq = moves[101][2:-1]
    q = pt(ord(sq[0]) - 97, 8 - (ord(sq[1]) - 97))
    check(ev("adaGo.exports().ce_is_legal(%d)" % q) == 0, p + "superko: ce_is_legal says no for ply 102 (%s)" % ev("(q) => adaGo.gtp(q)", q))
    click_pt(q)
    check(ev("adaGo.exports().ce_plies()") == 101 and ev("adaGo.exports().ce_answer()") == 7 and "Superko" in page.inner_text("#stText"),
          p + "superko: the click at ply 102 is refused with a note")

    # Robert's v0.4 game (542 plies, "?" in v0.4): scored through the page
    new_game(1903820231)
    page.select_option("#sizeSel", "19")
    humans()
    ok = ev("""(mv) => { const a = adaGo.exports(); let ok = 0;
        for (const m of mv.split(';').slice(1)) { const c = m.slice(2, 4);
          ok += c.length < 2 ? a.ce_pass() : a.ce_play((18 - (c.charCodeAt(1) - 97)) * 19 + (c.charCodeAt(0) - 97)); }
        adaGo.afterChange(); return ok; }""", ROBERT4)
    check(ok == 542 and ev("adaGo.exports().ce_status()") == 1 and ev("adaGo.result()") == "B+115.5"
          and "Black wins by 115.5" in page.inner_text("#stText"), p + "Robert's v0.4 game: 542 plies, scored B+115.5 (%s)" % ev("adaGo.result()"))

    # the search in the worker: thinking line, progress, think setting, Pause writes both files
    for box in ("#autoW", "#autoB"):
        if not page.is_checked(box):
            page.click(box)
    if page.is_checked("#dbgT"):
        page.click("#dbgT")
    page.select_option("#sizeSel", "9")
    page.select_option("#thinkSel", "1000")
    new_game(4242)
    page.click("#navPlay")
    page.wait_for_function("adaGo.exports().ce_plies() >= 6", timeout=90000)
    v1 = ev("adaGo.exports().ce_ply_visits(1)")
    check(v1 == 1000 and ev("adaGo.exports().ce_ply_auto(1)") == 1 and 0 <= ev("adaGo.exports().ce_ply_win(1)") <= 1000,
          p + "normal mode: 1000 playouts per move (%d), win rate recorded" % v1)
    info = page.inner_text("#engInfo")
    check(re.search(r"\d+ playouts \u00b7 win \d+\.\d% \u00b7 \d+ nodes \u00b7 \d+ ms", info) is not None or "searching" in info, p + "thinking line: playouts, win rate, nodes, ms (" + info + ")")
    check(len(page.inner_text("#engCands").split("|")) >= 3, p + "thinking line: top candidates (" + page.inner_text("#engCands") + ")")
    check(re.fullmatch(r"(Black|White) \d+\.\d%", page.inner_text("#engEval")) is not None, p + "Score box shows Black's winning chance (" + page.inner_text("#engEval") + ")")
    check(ev("adaGo.workerMoves()") >= 6, p + "moves came from the worker")
    page.select_option("#thinkSel", "64000")
    page.wait_for_function("document.getElementById('engInfo').textContent.startsWith('searching')", timeout=10000)
    check(page.is_visible("#thinkOv"), p + "thinking overlay while the search runs")
    n_before = len(downloads)
    plies_now = ev("adaGo.exports().ce_plies()")
    page.click("#navPlay")
    page.wait_for_timeout(900)
    new = downloads[n_before:]
    names = [d.suggested_filename for _, d in new]
    want_b = "ada-go-b-v0.6-s4242-p%d.json" % plies_now
    want_w = "ada-go-w-v0.6-s4242-p%d.json" % plies_now
    check(names == [want_b, want_w], p + "Pause writes the Black and White files: " + str(names))
    if len(new) == 2:
        gap = new[1][0] - new[0][0]
        check(gap >= 0.3, p + "the second file follows after about 0.4 s (%.2f s)" % gap)
        fb = json.loads(Path(new[0][1].path()).read_text())
        fw = json.loads(Path(new[1][1].path()).read_text())
        check(fb["reason"] == "pause" and fb["custom"]["side"] == "b" and fw["custom"]["side"] == "w"
              and fb["test_key"] == "ada-go/b/s4242/p%d" % plies_now and fb["schema"]["name"] == "poncelet-report",
              p + "pause files: reason, side, test_key")
        check(len(fb["custom"]["th"]) == (plies_now + 1) // 2 and len(fw["custom"]["th"]) == plies_now // 2
              and fb["custom"]["th"][0][4] == 1000 and "|" in fb["custom"]["th"][0][6], p + "pause files: one row per own move with playouts and candidates")
    check(ev("adaGo.exports().ce_running()") == 0, p + "paused")
    page.select_option("#thinkSel", "250")

    # Debug: Auto at full speed (search capped at 8 playouts), a whole 19x19 game
    page.select_option("#sizeSel", "19")
    page.click("#dbgT")
    new_game(777)
    n_before = len(downloads)
    t0 = ev("performance.now()")
    page.click("#navPlay")
    page.wait_for_function("adaGo.exports().ce_status() !== 0", timeout=60000)
    t1 = ev("performance.now()")
    st, plies, frames = ev("[adaGo.exports().ce_status(), adaGo.exports().ce_plies(), adaGo.frames()]")
    secs = (t1 - t0) / 1000
    timings[label] = (secs, plies, frames)
    check(st == 1 and plies > 300, p + "Debug 19x19 game ends by two passes (%d plies)" % plies)
    check(secs < 90, p + "Debug 19x19 game finishes in under 90 s (%.2f s, %d frames)" % (secs, frames))
    check(ev("adaGo.exports().ce_ply_visits(1)") == 8, p + "Debug caps the search at 8 playouts")
    check(ev("adaGo.exports().ce_debug()") == 1, p + "Debug is on")
    page.check("#fastT")
    check(ev("adaGo.exports().ce_fast()") == 1 and ev("adaGo.exports().ce_think_playouts()") == 8,
          p + "Debug still wins over Fast (8 playouts)")
    page.uncheck("#dbgT")
    check(ev("adaGo.exports().ce_think_playouts()") == 250 and ev("adaGo.exports().ce_think_budget_ms()") == 0,
          p + "Fast alone: 250 playouts, no clock cap")
    page.check("#dbgT")
    page.uncheck("#fastT")
    check(ev("adaGo.exports().ce_think_playouts()") == 8, p + "Debug restored at 8 after Fast is cleared")
    check(frames <= plies + 20, p + "redraws close to one per move or better (%d frames for %d plies)" % (frames, plies))
    rows = page.locator("#moveBody tbody tr:not(:has(td.resrow))").count()
    check(rows == (plies + 1) // 2, p + "scoresheet has every move (%d rows)" % rows)
    res = ev("adaGo.result()")
    check(re.fullmatch(r"[BW]\+\d+\.5", res) is not None and res in page.inner_text("#moveResult"), p + "result row with the score: " + res)
    page.wait_for_timeout(900)
    new = downloads[n_before:]
    names = [d.suggested_filename for _, d in new]
    check(names == ["ada-go-b-v0.6-s777-p%d.json" % plies, "ada-go-w-v0.6-s777-p%d.json" % plies], p + "game end writes both files once: " + str(names))
    if len(new) == 2:
        fb = json.loads(Path(new[0][1].path()).read_text())
        check(fb["reason"] == "end" and fb["custom"]["res"] == res and fb["custom"]["why"] == "two_passes"
              and fb["custom"]["mode"] == "worker-playouts-250" and fb["custom"]["debug"] is True, p + "end file: result, reason, mode")
        sgf_by_run[label + "-sidefile"] = fb["replay"]["moves"]
    check(not ev("adaGo.errors()"), p + "no Ada or JS errors recorded " + str(ev("adaGo.errors()")))
    if first:
        page.screenshot(path=str(SHOTS / "v0.6-game.png"), full_page=True)

    # report with the game
    page.click("#btnReport")
    check(page.is_visible("#mReport"), p + "Report opens the dialog")
    page.fill("#rpExpected", "smoke expectation")
    with page.expect_download(predicate=lambda d: "-f9-" in d.suggested_filename) as dl:
        page.click("#rpSave")
    d = dl.value
    rep = json.loads(Path(d.path()).read_text())
    check(rep["schema"] == {"name": "poncelet-report", "version": 1} and rep["stamp"] == stamp, p + "report: poncelet-report v1 with the stamp")
    check(rep["reason"] == "f9" and rep["seeds"]["master"] == 777 and rep["test_key"] == "ada-go/f9/s777/p%d" % plies and rep["expected"] == "smoke expectation", p + "report: reason, seed, test_key, expected")
    mv = rep["replay"]["moves"]
    check(mv.startswith(";B[") and mv.count(";") == plies and len(rep["custom"]["moves"]) == plies, p + "report: SGF moves for every ply")
    sgf = rep["replay"]["sgf"]
    check(sgf.startswith("(;GM[1]FF[4]") and "SZ[19]" in sgf and "KM[7.5]" in sgf and "RU[Chinese]" in sgf and sgf.endswith(")"), p + "report: full SGF game record")
    check(re.fullmatch(r"ada-go-f9-v0\.6-s777-p%d\.json" % plies, d.suggested_filename) is not None, p + "report file name: " + d.suggested_filename)
    check("RE[" + res + "]" in sgf and rep["custom"]["result"] == res and rep["custom"]["score_x10"] == ev("adaGo.exports().ce_score_x10()"), p + "report: scored result in SGF RE and custom")
    check(set(rep["custom"]["side_files"]) == {"b", "w"} and rep["engine"]["search"] == "mcts-uct-fit-v1" and rep["engine"]["mode"] == "worker", p + "report: side files and the search mode")
    check(re.fullmatch(r"[0-9a-f]{16}", rep["state_hash"]) and rep["state_hash"] == ev("adaGo.hash()") and "zobrist" in rep["state_hash_kind"], p + "report: Zobrist state_hash from the core")
    check(rep["custom"]["size"] == 19 and "superko" in rep["custom"]["ko_rule"], p + "report: size and ko rule")
    sgf_by_run[label] = mv
    if first:
        # the page in play: a 9x9 game against the engine, paused with the thinking line
        page.keyboard.press("Escape")
        page.click("#dbgT")
        page.select_option("#sizeSel", "9")
        page.select_option("#thinkSel", "1000")
        new_game(20261128)
        page.click("#navPlay")
        page.wait_for_function("adaGo.exports().ce_plies() >= 31", timeout=180000)
        page.click("#navPlay")
        page.wait_for_timeout(700)
        page.screenshot(path=str(SHOTS / "v0.6-page.png"), full_page=True)
        page.select_option("#thinkSel", "250")
    page.keyboard.press("F9")
    check(page.is_visible("#mReport"), p + "F9 opens the report dialog")
    page.keyboard.press("Escape")

    if label.startswith("http"):
        check(ev("adaGo.versionCheck") == "match", p + "version.txt check matches")
        pg2 = ctx.new_page()
        pg2.goto(url.split("?")[0] + "?engine=page&size=9&seed=5&playouts=50")
        pg2.wait_for_function("window.adaGo && adaGo.ready")
        if pg2.is_checked("#dbgT"):
            pg2.click("#dbgT")
        pg2.click("#navPlay")
        pg2.wait_for_function("adaGo.exports().ce_status() !== 0", timeout=180000)
        check(pg2.evaluate("adaGo.engineMode()") == "page" and pg2.evaluate("adaGo.exports().ce_ply_visits(1)") == 50
              and pg2.evaluate("adaGo.workerMoves()") == 0 and re.fullmatch(r"[BW]\+\d+\.5", pg2.evaluate("adaGo.result()")) is not None,
              p + "?engine=page: the same search on the page, ?playouts=50, game scored " + pg2.evaluate("adaGo.result()"))
        pg2.close()
        pg3 = ctx.new_page()
        pg3.goto(url.split("?")[0] + "?engine=fit&size=9&seed=11")
        pg3.wait_for_function("window.adaGo && adaGo.ready")
        check(pg3.evaluate("adaGo.exports().ce_fit_greedy()") == 1 and pg3.evaluate("adaGo.exports().ce_think_playouts()") == 0
              and pg3.evaluate("adaGo.exports().ce_think_budget_ms()") == 0,
              p + "?engine=fit: 0 playouts, no clock cap")
        pg3.evaluate("""() => {
          const a = adaGo.exports();
          a.ce_set_auto(0, 1); a.ce_set_auto(1, 1);
          if (!a.ce_running()) a.ce_toggle_run();
        }""")
        pg3.wait_for_function("adaGo.exports().ce_plies() >= 1", timeout=20000)
        pg3.evaluate("""() => { const a = adaGo.exports(); if (a.ce_running()) a.ce_toggle_run(); }""")
        check(pg3.evaluate("adaGo.exports().ce_ply_visits(1)") == 0
              and "fit " in pg3.inner_text("#engCands"),
              p + "?engine=fit: greedy move recorded with fit in the thinking line (" + pg3.inner_text("#engCands") + ")")
        pg3.close()
    else:
        check(ev("adaGo.versionCheck") == "skipped", p + "version check skipped on file://")

    # phone width
    page.set_viewport_size({"width": 390, "height": 844})
    page.click("#btnNew")
    check(ev("document.documentElement.scrollWidth <= window.innerWidth"), p + "no horizontal overflow at 390 px")
    check(not problems, p + "no console errors or page errors " + str(problems))
    b.close()


with sync_playwright() as pw:
    run(pw, (DOCS / "index.html").as_uri(), "file", True)
    srv = serve()
    run(pw, "http://127.0.0.1:%d/index.html?seed=777" % srv.server_address[1], "http", False)
    srv.shutdown()

for k, (secs, plies, frames) in timings.items():
    print("  timing %s: Debug 19x19 MCTS game (8 playouts/move) %.2f s, %d plies, %d frames" % (k, secs, plies, frames))
print("  board px at 1100x800 / 1920x1080:", sizes_seen)
check(sgf_by_run.get("file") and sgf_by_run.get("file") == sgf_by_run.get("http") == sgf_by_run.get("file-sidefile"), "seed 777 plays the same Debug game in both runs (and the end file holds it)")
print("web smoke: %d checks, %d failed" % (checks, fails))
sys.exit(1 if fails else 0)
