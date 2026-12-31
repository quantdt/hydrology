// Accessibility check of the explorer (WCAG 2.1 AA, axe), and a check that
// the app shows no link to the source code.
//
// The template's check examines each page when it opens. The explorer
// shows its app in a frame only after R starts in the browser, so that
// check cannot see the app. This script waits for the first chart of the
// app, and then runs axe in the frame, on each tab of the app.
//
//   node checks/explorer-a11y.mjs --dir _site --base /hydrology/
//   node checks/explorer-a11y.mjs --url https://quantdt.github.io/hydrology/explorer/
//
// Needs puppeteer-core and axe-core (npm), and Chrome (CHROME_PATH).
// It fails when axe finds a violation or the app shows a source code link.
// Results that need review are warnings.

import { createServer } from "node:http";
import { readFile, stat } from "node:fs/promises";
import { createRequire } from "node:module";
import path from "node:path";
import puppeteer from "puppeteer-core";

const require = createRequire(import.meta.url);
const axePath = require.resolve("axe-core/axe.min.js");

const args = Object.fromEntries(
  process.argv.slice(2).reduce((pairs, a, i, all) => (a.startsWith("--") ? [...pairs, [a.slice(2), all[i + 1]]] : pairs), [])
);
const TYPES = {
  ".html": "text/html", ".js": "text/javascript", ".mjs": "text/javascript", ".css": "text/css",
  ".json": "application/json", ".wasm": "application/wasm", ".svg": "image/svg+xml", ".png": "image/png",
  ".woff2": "font/woff2", ".gz": "application/gzip", ".so": "application/octet-stream", ".data": "application/octet-stream",
};

async function serve(dir, base) {
  const server = createServer(async (req, res) => {
    let p = decodeURIComponent(new URL(req.url, "http://x").pathname);
    if (!p.startsWith(base)) { res.writeHead(404); return res.end(); }
    let file = path.join(dir, p.slice(base.length));
    try {
      if ((await stat(file)).isDirectory()) file = path.join(file, "index.html");
      const body = await readFile(file);
      res.writeHead(200, { "Content-Type": TYPES[path.extname(file)] || "application/octet-stream" });
      res.end(body);
    } catch {
      res.writeHead(404); res.end();
    }
  });
  await new Promise((r) => server.listen(8090, "127.0.0.1", r));
  return server;
}

async function appFrame(page, selector, limitMs) {
  const t0 = Date.now();
  while (Date.now() - t0 < limitMs) {
    for (const f of page.frames()) {
      try {
        if (await f.$(selector)) return { frame: f, seconds: (Date.now() - t0) / 1000 };
      } catch { /* the frame is not ready */ }
    }
    await new Promise((r) => setTimeout(r, 500));
  }
  throw new Error(`no ${selector} in the explorer after ${limitMs / 1000} s`);
}

async function runAxe(frame, label) {
  await frame.addScriptTag({ path: axePath });
  const result = await frame.evaluate(async () =>
    // eslint-disable-next-line no-undef
    axe.run(document, { runOnly: { type: "tag", values: ["wcag2a", "wcag2aa", "wcag21a", "wcag21aa"] } })
  );
  for (const v of result.violations) {
    // The annotation names the first elements and the fix, because the job
    // log of a public repository needs a sign-in, but annotations do not.
    const where = v.nodes.slice(0, 2).map((n) => `${n.target.join(" ")} [${n.html.slice(0, 120)}] ${n.failureSummary.replace(/\s+/g, " ")}`).join(" | ");
    console.log(`::error title=Explorer accessibility (${label})::${v.id}: ${v.help} (${v.nodes.length} elements). ${where}`);
    for (const n of v.nodes.slice(0, 5)) console.log(`    ${n.target.join(" ")}: ${n.failureSummary.replace(/\s+/g, " ")}`);
  }
  for (const v of result.incomplete) {
    console.log(`::warning title=Explorer accessibility (${label})::needs review: ${v.id}: ${v.help} (${v.nodes.length} elements)`);
  }
  console.log(`${label}: ${result.violations.length} violations, ${result.incomplete.length} results that need review, ${result.passes.length} passed rules`);
  return result.violations.length;
}

// A QDT demo shows no link to its source code, to its repository on GitHub
// or to the logs of its runs. The app shows its text only after R starts, so
// the check of the built files (checks/source_links.py) cannot see all of it.
async function sourceLinks(frame, label) {
  const found = await frame.evaluate(() => {
    const out = [];
    for (const a of document.querySelectorAll("a[href]")) {
      if (/github\.com/i.test(a.href)) out.push(`a link to ${a.href}`);
    }
    if (/source code/i.test(document.body ? document.body.innerText : "")) out.push('the words "Source code"');
    return out;
  });
  for (const f of found) console.log(`::error title=Source code link (${label})::The explorer shows ${f}. A QDT demo shows no link to its source code.`);
  console.log(`${label}: ${found.length} source code links`);
  return found.length;
}

const base = args.base || "/";
const server = args.dir ? await serve(args.dir, base) : null;
const url = args.url || `http://127.0.0.1:8090${base}explorer/`;
const browser = await puppeteer.launch({
  executablePath: process.env.CHROME_PATH,
  headless: true,
  args: ["--no-sandbox", "--disable-dev-shm-usage"],
});
let failures = 0;
try {
  const page = await browser.newPage();
  await page.setViewport({ width: 1366, height: 768 });
  await page.goto(url, { waitUntil: "domcontentloaded", timeout: 120000 });
  const { frame, seconds } = await appFrame(page, "#compare_plot img", 240000);
  console.log(`The explorer showed its first chart after ${seconds.toFixed(1)} s`);
  // The outer page holds the app frame. Each frame needs a title (WCAG 4.1.2).
  // On December 31, 2026, one run found a frame without a title, and the next
  // run did not. Shinylive's only frame has a title, so the other frame was
  // there for a short time. For this reason, the check looks again after 5 s.
  // A frame that stays without a title still fails, and the error shows it.
  const untitledFrames = () =>
    page.$$eval("iframe", (fs) => fs.filter((f) => !f.title).map((f) => f.outerHTML.slice(0, 160)));
  let untitled = await untitledFrames();
  if (untitled.length) {
    console.log(`::warning title=Explorer accessibility (outer page)::A frame without a title, so look again after 5 s: ${untitled.join(" | ")}`);
    await new Promise((r) => setTimeout(r, 5000));
    untitled = await untitledFrames();
  }
  if (untitled.length) {
    console.log(`::error title=Explorer accessibility (outer page)::${untitled.length} frame(s) without a title attribute: ${untitled.join(" | ")}`);
    failures += 1;
  }
  failures += await sourceLinks(page.mainFrame(), "outer page");
  failures += await sourceLinks(frame, "Compare gages");
  failures += await runAxe(frame, "Compare gages");
  const tab = await frame.$$("a.nav-link");
  for (const t of tab) {
    if ((await frame.evaluate((e) => e.textContent.trim(), t)) === "One gage") { await t.click(); break; }
  }
  await frame.waitForSelector("#one_plot img", { timeout: 60000 });
  await new Promise((r) => setTimeout(r, 1500));
  failures += await sourceLinks(frame, "One gage");
  failures += await runAxe(frame, "One gage");
} finally {
  await browser.close();
  if (server) server.close();
}
process.exit(failures ? 1 : 0);
