#!/usr/bin/env python3
"""Embed the wasm into the page template: embed.py go.wasm template.html out.html "STAMP"."""
import base64
import sys

wasm, template, out, stamp = sys.argv[1:5]
html = open(template, encoding="utf-8").read()
for marker in ("__STAMP__", "__WASM_BASE64__"):
    if marker not in html:
        sys.exit("marker %s missing from %s" % (marker, template))
b64 = base64.b64encode(open(wasm, "rb").read()).decode("ascii")
html = html.replace("__WASM_BASE64__", b64).replace("__STAMP__", stamp)
open(out, "w", encoding="utf-8").write(html)
