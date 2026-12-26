#!/usr/bin/env python3
"""Run the Getting Better product page checks with a clean Chrome profile.

In a Python 3.12 virtual environment on a Mac with Google Chrome installed:
    python -m pip install playwright==1.66.1 axe-playwright-python==0.1.10
    python Tests/check_web.py

The local preview serves only Website under its production URL prefix on loopback.
Use --seed to replay navigation or --live to check the public page after deployment.
Budgets apply to the local preview, on a fresh 390x844 touch or 1366x900 desktop page.
Require a usable heading and controls within 2.5 s, a 32 MiB JavaScript heap ceiling
(sampled before and after interaction, excluding native codecs and axe), and a visible
scroll response within 500 ms for both the first and subsequent fast wheel gestures.
Chrome emulation and axe do not replace hardware and screen reader checks.
"""

import argparse
import random
import re
import sys
from contextlib import contextmanager
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from tempfile import TemporaryDirectory
from threading import Thread
from time import monotonic

from axe_playwright_python.sync_playwright import Axe
from playwright.sync_api import expect, sync_playwright

SLUG = "gettingbetter"
SITE = Path(__file__).resolve().parents[1] / "Website"


class Preview(SimpleHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def copyfile(self, source, output):
        try:
            super().copyfile(source, output)
        except (BrokenPipeError, ConnectionResetError):
            pass  # Chrome cancels pending video reads on theme changes.


@contextmanager
def preview(live):
    if live:
        yield f"https://cmgarcia.com/{SLUG}/"
        return
    with TemporaryDirectory() as root:
        (Path(root) / SLUG).symlink_to(SITE, target_is_directory=True)
        handler = partial(Preview, directory=root)
        with ThreadingHTTPServer(("127.0.0.1", 0), handler) as server:
            Thread(target=server.serve_forever, daemon=True).start()
            try:
                yield f"http://127.0.0.1:{server.server_port}/{SLUG}/"
            finally:
                server.shutdown()


def audit(page):
    report = Axe().run(page, options={
        "runOnly": {"type": "tag", "values": [
            "wcag2a", "wcag2aa", "wcag21a", "wcag21aa", "wcag22aa"
        ]},
        "resultTypes": ["violations"],
    })
    if report.violations_count:
        raise AssertionError(report.generate_report())


def check_copy(page):
    # The introduction and link previews should identify the journal without the demos.
    journal = re.compile(r"journal", re.IGNORECASE)
    expect(page.get_by_role("heading", level=1, name=journal)).to_be_visible()
    expect(page).to_have_title(journal)
    expect(page.locator('meta[property="og:title"]')).to_have_attribute("content", page.title())
    for selector in ('meta[name="description"]', 'meta[property="og:description"]'):
        expect(page.locator(selector)).to_have_attribute("content", journal)
        expect(page.locator(selector)).to_have_attribute("content", re.compile("recovery timeline"))
    expect(page.locator('meta[property="og:image:alt"]')).to_have_attribute("content", re.compile("sunrise"))
    tour = page.locator("#tour")
    expect(tour).to_contain_text("Minimal")
    expect(tour).to_contain_text("save a memory")
    expect(tour).to_contain_text("arrows")
    expect(tour).to_contain_text("selected dates")
    expect(tour.locator("img")).to_have_attribute("alt", re.compile("sunrise"))
    expect(tour.locator("video")).to_have_attribute("aria-label", re.compile("recovery timeline"))
    expect(page.get_by_role("link", name="How it works")).to_have_attribute("href", "#tour")
    check = page.locator(".check")
    expect(check).to_contain_text("Insights")
    expect(check.locator("img")).to_have_attribute("alt", re.compile("Steady.*Calm.*Hopeful"))
    expect(check.locator("video")).to_have_attribute("aria-label", re.compile("Journey.*Insights"))
    expect(page.locator(".help")).to_contain_text("My Plan")
    tools = page.locator("#tools")
    for label in ("In the moment", "Reflection and planning", "Practice history"):
        expect(tools).to_contain_text(label)
    privacy = page.locator("#privacy")
    expect(privacy.get_by_role("heading", name="Privacy")).to_be_visible()
    expect(privacy).to_contain_text("iCloud")
    expect(privacy).to_contain_text("unencrypted")


def check_layout(page, scale):
    # Test root text enlargement separately from phone viewport emulation.
    page.evaluate("scale => document.documentElement.style.fontSize = scale", scale)
    issues = page.evaluate("""width => {
        const issues = [];
        const doc = document.documentElement;
        if (doc.scrollWidth > width + 1) issues.push('page width ' + doc.scrollWidth);
        for (const e of document.querySelectorAll('h1,h2,h3,p,button,a,li,small,strong')) {
            const r = e.getBoundingClientRect();
            if (!r.width || !r.height) continue;
            if (r.left < -1 || r.right > width + 1 ||
                (e.clientWidth && e.scrollWidth > e.clientWidth + 2) ||
                (getComputedStyle(e).overflowY !== "visible" &&
                 e.clientHeight && e.scrollHeight > e.clientHeight + 2)) {
                issues.push(e.tagName + ' ' + e.innerText.trim().slice(0,55));
            }
        }
        return issues;
    }""", page.viewport_size["width"])
    if issues:
        raise AssertionError(f"Overflow at {scale} text: {issues}")


def scroll_latency(page):
    # Measure input to the next frame after a real viewport change.
    elapsed = []
    for delta in (1750, -1750, 1750, -1750):
        before = page.evaluate("scrollY")
        start = monotonic()
        page.mouse.wheel(0, delta)
        page.wait_for_function("y => Math.abs(scrollY-y) > 100", arg=before)
        page.evaluate("new Promise(resolve => requestAnimationFrame(() => resolve()))")
        elapsed.append(round((monotonic() - start) * 1000, 1))
    return elapsed


def anchors(page, rng):
    links = page.locator('a[href^="#"]')
    targets = links.evaluate_all("links => links.map(link => link.hash)")
    if "#tour" not in targets:
        raise AssertionError("Missing tour link")
    for target in set(targets):
        expect(page.locator(target)).to_have_count(1)
    # Exercise only in-page links, never third-party destinations or phone actions.
    visible = [link for link in links.all() if link.is_visible()]
    assert visible, "No in-page links available"
    rng.shuffle(visible)
    for link in visible:
        destination = link.get_attribute("href")
        # Position only the source link. Let the browser perform the actual
        # fragment navigation, without a competing smooth scroll from focus().
        link.evaluate("""a => {
            a.scrollIntoView({behavior: "instant", block: "center"});
            a.focus({preventScroll: true});
        }""")
        expect(link).to_be_focused()
        page.keyboard.press("Enter")
        page.wait_for_function("""hash => {
            if (location.hash !== hash) return false;
            const doc = document.documentElement;
            const padding = parseFloat(getComputedStyle(doc).scrollPaddingTop) || 0;
            const top = document.querySelector(hash).getBoundingClientRect().top;
            const atEnd = scrollY + innerHeight >= doc.scrollHeight - 1;
            return Math.abs(top - padding) <= 1 || (atEnd && top >= padding && top < innerHeight);
        }""", arg=destination)
        expect(page.locator(destination)).to_be_in_viewport()


def playing(page, movie, name):
    expect(movie).to_be_in_viewport()
    page.wait_for_function("""({video, name}) =>
        video.currentSrc.endsWith('/' + name) && video.videoWidth > 0 &&
        video.muted && video.loop && !video.paused && video.currentTime > .05 &&
        video.getVideoPlaybackQuality().totalVideoFrames > 1""",
        arg={"video": movie.element_handle(), "name": name})


def exercise(page, rng, theme, phone):
    ids = ["garden", "spaces", "check", "support", "tools"]
    rng.shuffle(ids)
    for demo in ids:
        movie = page.locator(f"#demo-{demo}")
        movie.evaluate("v => v.scrollIntoView({block:'center',behavior:'instant'})")
        assert len(movie.get_attribute("aria-label")) > 10
        stem = demo + ("-dark" if theme == "dark" else "")
        assert movie.get_attribute("poster").endswith(f"/{stem}.png")
        playing(page, movie, stem + ".mp4")
        toggle = page.locator(f'button[aria-controls="demo-{demo}"]')
        expect(toggle).to_be_visible()
        expect(toggle).to_have_text("Pause demo")
        if phone:
            toggle.tap()
        else:
            toggle.press("Space")
        expect(movie).to_have_js_property("paused", True)
        expect(toggle).to_have_text("Play demo")
        if demo == "spaces":
            expect(toggle).to_have_accessible_name("Play demo for the recovery timeline")
            page.locator("footer").scroll_into_view_if_needed()
            expect(movie).not_to_be_in_viewport()
            movie.scroll_into_view_if_needed()
            expect(movie).to_have_js_property("paused", True)
        toggle.press("Enter")
        playing(page, movie, stem + ".mp4")

    page.locator("footer").scroll_into_view_if_needed()
    expect(page.locator("#demo-spaces")).to_have_js_property("paused", True)


def stills(page, theme):
    pictures = page.locator(".row .shot-static")
    expect(pictures).to_have_count(page.locator(".row video").count())
    for image in pictures.all():
        image.scroll_into_view_if_needed()
        expect(image).to_be_visible()
        image.evaluate("img => img.decode()")
        assert image.evaluate("img => img.naturalWidth > 0 && img.alt.length > 10")
        assert image.evaluate("img => img.currentSrc.endsWith('-dark.png')") == (theme == "dark")
    assert page.locator("video").evaluate_all("movies => movies.every(video => video.paused)")
    expect(page.locator(".row figure button:visible")).to_have_count(0)


def run(browser, url, options, width, height, theme):
    phone = width < 700
    rng = random.Random(options.seed)
    page = browser.new_page(viewport={"width": width, "height": height},
                            is_mobile=phone, has_touch=phone, color_scheme=theme)
    page.set_default_timeout(12000 if options.live else 5000)
    errors = []
    page.on("pageerror", lambda error: errors.append(str(error)))
    page.on("response", lambda r: errors.append(f"{r.url} {r.status}") if r.status >= 400 else None)
    cdp = page.context.new_cdp_session(page)
    print(f"{width}x{height} {theme} seed={options.seed}", flush=True)
    page.goto(url, wait_until="domcontentloaded")
    expect(page.get_by_role("heading", level=1)).to_be_visible()
    expect(page.locator('.row figure button').first).to_be_visible()
    ready = round(page.evaluate("performance.now()"))
    check_layout(page, "100%")
    check_copy(page)
    for logo in page.locator("header img, footer img").all():
        logo.evaluate("img => img.decode()")
    if not options.full:
        audit(page)
        print(f"Ready {ready} ms (essential check)", flush=True)
        if errors:
            raise AssertionError(errors)
        page.close()
        return
    heap = [cdp.send("Runtime.getHeapUsage")["usedSize"]]
    scrolls = scroll_latency(page)
    page.keyboard.press("Tab")
    expect(page.locator("a:focus, button:focus")).to_have_count(1)
    anchors(page, rng)
    exercise(page, rng, theme, phone)
    heap.append(cdp.send("Runtime.getHeapUsage")["usedSize"])
    peak = round(max(heap) / (1024 ** 2), 2)
    print(f"Ready {ready}/2500 ms, sampled heap {peak}/32 MiB, "
          f"scrolls {scrolls}/500 ms", flush=True)
    if not (options.live or options.push) and (ready > 2500 or peak > 32 or max(scrolls) > 500):
        raise AssertionError("Local performance budget exceeded")
    audit(page)
    page.emulate_media(reduced_motion="reduce")
    page.reload(wait_until="domcontentloaded")
    stills(page, theme)
    check_layout(page, "200%")
    audit(page)
    if errors:
        raise AssertionError(errors)
    page.close()


if __name__ == "__main__":
    if not __debug__:
        sys.exit("Run without -O to enable all assertions")
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--seed", type=int, default=20261224)
    parser.add_argument("--full", action="store_true", help="Run full 4-profile media, scroll, and budget matrix")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--live", action="store_true")
    mode.add_argument("--push", action="store_true", help="Check essential UI and accessibility")
    args = parser.parse_args()
    profiles = ([(w, h, m) for w, h in ((390, 844), (1366, 900)) for m in ("light", "dark")]
                if args.full else [(390, 844, "light")])
    with preview(args.live) as address, sync_playwright() as api:
        chrome = api.chromium.launch(channel="chrome")
        print(f"Chrome {chrome.version} {address}", flush=True)
        for width, height, theme in profiles:
            run(chrome, address, args, width, height, theme)
        chrome.close()
    print("Product page checks passed")
