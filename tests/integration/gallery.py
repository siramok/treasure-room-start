"""Validate client-area PNGs and build the offline language report."""
# cspell:ignore IHDR minmax figcaption

import base64
import struct

from profile_swap import digest, require

LOCALES = {
    "en": "English", "jp": "Japanese", "de": "German", "es": "Spanish",
    "ru": "Russian", "kr": "Korean", "zh": "Simplified Chinese", "fr": "French",
}
SCREENS = {
    "search": "Search in progress", "rooms": "Rooms", "curses": "Curses",
    "settings": "Settings", "result": "Last search", "about": "About",
}


SHOWCASE = (*SCREENS, "floor", "alternatives", "preferences", "saved", "master")


def frames(directory, language, size=(640, 360), screens=SCREENS):
    require(language in LOCALES, "Unknown screenshot language")
    paths = [directory / f"{language}-{name}.png" for name in screens]
    require(len({digest(path) for path in paths}) == len(paths), "Duplicate screenshots")
    for path in paths:
        with path.open("rb") as stream:
            header = stream.read(24)
        require(header[:8] == b"\x89PNG\r\n\x1a\n" and header[12:16] == b"IHDR" and
                struct.unpack(">II", header[16:24]) == size,
                f"Unexpected image dimensions or cropped client area in {path.name}")
    return paths


def write_gallery(directory, languages, size=(640, 360)):
    """Embed the original PNGs. No scripts, network calls, paths or game logs."""
    html = ["""<!doctype html>
<html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width">
<title>Treasure Room Start · Language review</title>
<style>
*{box-sizing:border-box}
body{margin:auto;padding:1.5rem;max-width:1360px;background:#191817;color:#f7eee6;
  font:16px/1.5 system-ui,sans-serif}
h1{margin:0;font-size:clamp(1.5rem,4vw,2.5rem);letter-spacing:-.035em}
h2{margin:2rem 0 .8rem;color:#ffd681}
p{color:#dbd0c6;max-width:76ch;margin:.5rem 0 1rem}
nav{display:flex;flex-wrap:wrap;gap:.5rem 1rem;padding:1rem 0;
  border-block:1px solid #605248}
a{color:#ffd681;text-underline-offset:.2em}
div{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,530px),1fr));gap:1rem}
figure{margin:0;background:#272421}
figcaption{padding:.55rem .9rem}
img{display:block;width:100%;height:auto;image-rendering:pixelated}
footer{padding:1rem 0}
</style>
<header id="top"><h1>Treasure Room Start</h1>
<p>Repentance+ · Mod Config Menu · SIZE</p>
<p>The test supplies a language code to TRS and renders sample search and result data
in Isaac. The menu controls follow MCM’s own language. The Curses page shows the
saved choices while starting curses are disabled.</p></header><nav>"""]
    html[0] = html[0].replace("SIZE", f"{size[0]} × {size[1]}")
    for code in languages:
        html.append(f'<a href="#{code}">{LOCALES[code]}</a>')
    html.append("</nav>")
    for code in languages:
        title = LOCALES[code]
        html.append(f'<section id="{code}"><h2>{title}</h2><div>')
        for label, path in zip(SCREENS.values(), frames(directory, code, size), strict=True):
            data = base64.b64encode(path.read_bytes()).decode("ascii")
            html.append(f'<figure><img alt="{title} · {label}" src="data:image/png;base64,{data}">'
                        f'<figcaption>{label}</figcaption></figure>')
        html.append('</div><footer><a href="#top">All languages</a></footer></section>')
    html.append("</html>")
    output = directory / "index.html"
    with output.open("x", encoding="utf8") as dest:
        dest.write("\n".join(html))
    return output
