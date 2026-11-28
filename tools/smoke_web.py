#!/usr/bin/env python3
"""Web smoke (bot-side): loads the built docs/index.html headless in Chromium,
once from file:// and once from a local http server, and checks the wasm, the
stamp, the 9x9 board with its five star points, the controls and a report.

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


def run(pw, url, label, first):
    b = pw.chromium.launch()
    ctx = b.new_context(viewport={"width": 1100, "height": 760}, accept_downloads=True)
    page = ctx.new_page()
    problems = []
    page.on("console", lambda m: problems.append(m.text) if m.type == "error" else None)
    page.on("pageerror", lambda e: problems.append(str(e)))
    page.goto(url)
    page.wait_for_function("window.adaGo && window.adaGo.ready", timeout=10000)
    p = label + ": "

    # wasm and stamp
    stamp = page.inner_text("#stamp")
    want = (DOCS / "version.txt").read_text().strip()
    check(page.evaluate("adaGo.wasmBytes") > 500, p + "wasm module loaded")
    check(page.evaluate("typeof adaGo.exports().ce_version") == "function", p + "ce_* exports present")
    m = re.fullmatch(r"v(\d+)\.(\d+) b(\d{8})-(\d{4}) ([0-9a-f]{7}|nogit)\+?", stamp)
    check(m is not None, p + "stamp format vMAJOR.MINOR bYYYYMMDD-HHMM sha: " + stamp)
    check(stamp == want, p + "stamp equals docs/version.txt")
    check(page.evaluate("adaGo.stamp") == stamp, p + "stamp in the script equals the one shown")
    if m:
        check(page.evaluate("adaGo.exports().ce_version()") == int(m[1]) * 1000 + int(m[2]), p + "ce_version matches the stamp")
        built = datetime.strptime(m[3] + m[4], "%Y%m%d%H%M")
        now = datetime.now(ZoneInfo("Europe/Berlin")).replace(tzinfo=None)
        check(abs((now - built).total_seconds()) < 6 * 3600, p + "stamp time is Berlin time of today")

    # the board
    n = int(page.get_attribute("#board", "data-size"))
    check(n == 9, p + "9x9 board")
    check(page.locator("#board .ln.h").count() == 9 and page.locator("#board .ln.v").count() == 9, p + "9 + 9 grid lines")
    check(page.locator("#board .star").count() == 5, p + "5 star points")
    stars = page.evaluate("[...document.querySelectorAll('#board .star')].map(e => [+e.getAttribute('cx'), +e.getAttribute('cy')])")
    pts = sorted(((x - 52) // 40, 8 - (y - 52) // 40) for x, y in stars)
    check(pts == sorted([(2, 2), (6, 2), (2, 6), (6, 6), (4, 4)]), p + "star points at C3 G3 C7 G7 E5")
    cx = page.evaluate("[...document.querySelectorAll('#board .coord.top')].map(e => e.textContent).join('')")
    cy = page.evaluate("[...document.querySelectorAll('#board .coord.lft')].map(e => e.textContent).join('')")
    check(cx == "ABCDEFGHJ", p + "column letters A-J without I")
    check(cy == "123456789", p + "row numbers 1-9")
    check(page.locator("#board .coord").count() == 36, p + "coordinates on all four sides")
    check(page.eval_on_selector("#board .bg", "e => getComputedStyle(e).fill") == "rgb(210, 170, 110)", p + "board colour #D2AA6E")
    check(page.eval_on_selector("#board .ln", "e => getComputedStyle(e).stroke") == "rgb(0, 0, 0)", p + "black grid lines")
    check(page.locator("#board .stone").count() == 0 and page.locator("#board .last").count() == 0, p + "empty board, no last-move mark")
    box = page.eval_on_selector("#board", "e => { const r = e.getBoundingClientRect(); return [r.width, r.height]; }")
    check(abs(box[0] - box[1]) < 1 and box[0] > 300, p + "board is square and large")

    # chrome
    check(page.inner_text("#clkB") == "10:00" and page.inner_text("#clkW") == "10:00", p + "clocks 10:00")
    check("Black to play" in page.inner_text("#stText"), p + "Black to play")
    check("9\u00d79" in page.inner_text("#level") and "6.5" in page.inner_text("#level"), p + "level line: 9x9, komi 6.5")
    check(page.is_checked("#autoB") and page.is_checked("#autoW") and not page.is_checked("#dbgT"), p + "Auto Black/White on, Debug off")
    check(page.inner_text("#btnNew") == "NEW" and page.inner_text("#btnReport") == "Report", p + "NEW and Report buttons")
    check(page.locator(".flag").count() == 4, p + "four language flags")
    pink = page.evaluate("""() => [...document.querySelectorAll('body *')].filter(e => {
        const c = getComputedStyle(e).backgroundColor.match(/\\d+/g); if (!c) return false;
        const [r, g, b] = c.map(Number); return r > 200 && b > 140 && g < 130 && (c[3] === undefined || +c[3] !== 0); }).length""")
    check(pink == 0, p + "no pink anywhere")
    over = page.evaluate("document.documentElement.scrollWidth <= window.innerWidth")
    check(over, p + "no horizontal overflow at 1100 px")

    if first:
        page.screenshot(path=str(SHOTS / "v0.1-page.png"))

    # seeds and NEW
    check(page.evaluate("adaGo.exports().ce_seed()") == page.evaluate("adaGo.seed()"), p + "seed in the core equals the page's seed")
    page.fill("#seedIn", "12345")
    page.click("#btnNew")
    check(page.evaluate("adaGo.exports().ce_seed()") == 12345 and page.input_value("#seedIn") == "", p + "typed seed used by NEW, field cleared")
    page.click("#btnNew")
    s2 = page.evaluate("adaGo.exports().ce_seed()")
    check(1 <= s2 <= 2147483646 and s2 != 12345, p + "empty field: new random seed")
    page.fill("#seedIn", "abc")
    page.keyboard.press("Enter")
    s3 = page.evaluate("adaGo.exports().ce_seed()")
    check(1 <= s3 <= 2147483646, p + "invalid seed: random seed")

    # languages
    for code, new_label, black in (("de", "NEU", "Schwarz"), ("es", "NUEVA", "Negras"), ("fr", "NOUVELLE", "Noir"), ("en-GB", "NEW", "Black")):
        page.click(f'.flag[data-lang="{code}"]')
        check(page.get_attribute("html", "lang") == code and page.inner_text("#btnNew") == new_label
              and black in page.inner_text("#clocks"), p + "language " + code)

    # the render path: stones and the last-move mark (positions are loaded through the ABI)
    page.evaluate("""() => { const a = adaGo.exports(); a.ce_new_game(4242);
        a.ce_set_stone(40, 1); a.ce_set_stone(41, 2); a.ce_set_stone(0, 1); a.ce_set_last_move(41); adaGo.redraw(); }""")
    check(page.locator("#board .stone.b").count() == 2 and page.locator("#board .stone.w").count() == 1, p + "stones drawn from ce_stone_at")
    check(page.locator("#board .last.on-w").count() == 1, p + "last-move ring on the last stone")
    check("2/1" in page.inner_text("#stText"), p + "stone counts shown")
    if first:
        page.screenshot(path=str(SHOTS / "v0.1-page-stones.png"))
        page.evaluate("() => { adaGo.exports().ce_set_last_move(10); adaGo.redraw(); }")
        check(page.locator("#board .last.on-e").count() == 1, p + "last-move square on an empty point")

    # report: button and F9
    page.evaluate("() => { adaGo.exports().ce_new_game(31337); adaGo.redraw(); }")
    with page.expect_download() as dl:
        page.click("#btnReport")
    d = dl.value
    rep = json.loads(Path(d.path()).read_text())
    check(rep["schema"] == {"name": "poncelet-report", "version": 1} and rep["stamp"] == stamp, p + "report: poncelet-report v1 with the stamp")
    check(rep["reason"] == "f9" and rep["seeds"]["master"] == 31337 and rep["test_key"] == "ada-go/f9/s31337/p0", p + "report: reason, seed, test_key")
    check(rep["state"]["board_size"] == 9 and len(rep["state"]["board"]) == 81, p + "report: board state")
    check(re.fullmatch(r"ada-go-f9-v\d+\.\d+-s31337-p0\.json", d.suggested_filename) is not None, p + "report file name: " + d.suggested_filename)
    with page.expect_download() as dl2:
        page.keyboard.press("F9")
    check(json.loads(Path(dl2.value.path()).read_text())["reason"] == "f9", p + "F9 key writes a report")

    if label.startswith("http"):
        check(page.evaluate("adaGo.versionCheck") == "match", p + "version.txt check matches")
    else:
        check(page.evaluate("adaGo.versionCheck") == "skipped", p + "version check skipped on file://")

    # phone width
    page.set_viewport_size({"width": 390, "height": 844})
    page.evaluate("() => { adaGo.exports().ce_new_game(5); adaGo.redraw(); }")
    check(page.evaluate("document.documentElement.scrollWidth <= window.innerWidth"), p + "no horizontal overflow at 390 px")
    if first:
        page.screenshot(path=str(SHOTS / "v0.1-page-phone.png"), full_page=True)

    check(not problems, p + "no console errors or page errors " + str(problems))
    b.close()


with sync_playwright() as pw:
    run(pw, (DOCS / "index.html").as_uri(), "file", True)
    srv = serve()
    run(pw, "http://127.0.0.1:%d/index.html?seed=777" % srv.server_address[1], "http", False)
    srv.shutdown()

print("web smoke: %d checks, %d failed" % (checks, fails))
sys.exit(1 if fails else 0)
