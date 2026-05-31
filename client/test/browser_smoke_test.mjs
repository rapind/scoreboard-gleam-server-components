#!/usr/bin/env node

// Real browser smoke tests for the Baseline app.
//
// Starts an isolated Mist server, runs Playwright-driven scenarios in a
// real browser, then cleans up the server and test database.
//
// Prerequisites:
//   cd client && npm install              # install Playwright etc
//   npx playwright install chromium       # download browser binary
//
// Usage:
//   cd client && npm run test:browser
//
// Notes:
//   The app opens the server component shadow root so browser tests can assert
//   user-visible content without reaching into Lustre runtime internals.

import { chromium } from "playwright";
import { spawn, execSync } from "child_process";
import { fileURLToPath } from "url";
import path from "path";
import fs from "fs";
import net from "net";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(__dirname, "../..");
const SERVER_DIR = path.join(ROOT, "server");
const CLIENT_BUILD = path.join(
  ROOT,
  "client",
  "build",
  "dev",
  "javascript",
  "client",
  "client.mjs",
);
let port = 0;
let baseUrl = "";
const DB_PATH = path.join(
  SERVER_DIR,
  "db",
  `browser-test-${Date.now()}-${Math.random().toString(36).slice(2, 6)}.db`,
);

let serverProcess = null;
let browser = null;

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

function log(msg) {
  console.log(`[browser-smoke] ${msg}`);
}

async function sleep(ms) {
  return new Promise((r) => setTimeout(r, ms));
}

async function waitForServerComponentText(page, pattern, timeout = 10000) {
  try {
    await page.waitForFunction(
      (source) => {
        const element = document.querySelector("lustre-server-component");
        const text = element?.shadowRoot?.textContent || "";
        return new RegExp(source).test(text);
      },
      pattern.source,
      { timeout },
    );
  } catch (err) {
    const text = await page.evaluate(() => {
      const element = document.querySelector("lustre-server-component");
      return element?.shadowRoot?.textContent || "";
    });
    throw new Error(`Timed out waiting for ${pattern}; current text: ${text}`);
  }
}

function serverComponent(page) {
  return page.locator("lustre-server-component");
}

function visibleInServerComponent(page, selector, options = {}) {
  return serverComponent(page).locator(selector, options).filter({
    visible: true,
  });
}

function signInCodeInput(page) {
  return visibleInServerComponent(page, 'input[name="code"]');
}

async function getFreePort() {
  return new Promise((resolve, reject) => {
    const server = net.createServer();
    server.unref();
    server.on("error", reject);
    server.listen(0, "127.0.0.1", () => {
      const address = server.address();
      server.close(() => {
        if (address && typeof address === "object") {
          resolve(address.port);
        } else {
          reject(new Error("could not allocate a free port"));
        }
      });
    });
  });
}

function buildClient() {
  log("building client JS");
  execSync("gleam build", { cwd: path.join(ROOT, "client"), stdio: "pipe", timeout: 60000 });
  if (!fs.existsSync(CLIENT_BUILD)) {
    throw new Error(`Client build not found at ${CLIENT_BUILD} after gleam build.`);
  }
  log("client build ready");
}

function prepareDatabase() {
  log(`preparing test database: ${DB_PATH}`);
  execSync(
    `gleam run -m marmot reset --database "${DB_PATH}"`,
    { cwd: SERVER_DIR, stdio: "pipe", timeout: 60000 },
  );
  log("test database ready");
}

function startServer() {
  return new Promise((resolve, reject) => {
    log(`starting server on port ${port}`);

    const proc = spawn("gleam", ["run", "-m", "browser_test_runner"], {
      cwd: SERVER_DIR,
      env: {
        ...process.env,
        PORT: String(port),
        DB_PATH: DB_PATH,
      },
      stdio: ["ignore", "pipe", "pipe"],
    });

    serverProcess = proc;

    let started = false;
    const timeout = setTimeout(() => {
      if (!started) {
        proc.kill();
        reject(new Error("Server did not start within 30 seconds"));
      }
    }, 30000);

    proc.stdout.on("data", (data) => {
      const text = data.toString();
      process.stdout.write(`[server] ${text}`);
      if (text.includes("READY") && !started) {
        started = true;
        clearTimeout(timeout);
        resolve();
      }
    });

    proc.stderr.on("data", (data) => {
      process.stderr.write(`[server:err] ${data}`);
    });

    proc.on("exit", (code) => {
      if (!started) {
        clearTimeout(timeout);
        reject(new Error(`Server exited with code ${code} before READY`));
      }
    });

    proc.on("error", (err) => {
      if (!started) {
        clearTimeout(timeout);
        reject(new Error(`Failed to spawn server: ${err.message}`));
      }
    });
  });
}

async function cleanup() {
  log("cleaning up...");

  if (serverProcess) {
    serverProcess.kill("SIGTERM");
    await sleep(2000);
    if (!serverProcess.killed) {
      serverProcess.kill("SIGKILL");
    }
    serverProcess = null;
  }

  if (browser) {
    await browser.close().catch(() => {});
    browser = null;
  }

  if (DB_PATH && fs.existsSync(DB_PATH)) {
    fs.unlinkSync(DB_PATH);
    log(`deleted ${DB_PATH}`);
  }
}

// ---------------------------------------------------------------------------
// Test scenarios
// ---------------------------------------------------------------------------

async function testPublicPageLoads(browserInstance) {
  log("");
  log("=== Test 1: Public page loads with WebSocket content ===");
  const page = await browserInstance.newPage();

  await page.goto(`${baseUrl}/games`, { waitUntil: "domcontentloaded" });
  // The server component content arrives after the browser runtime opens a
  // WebSocket and receives Lustre patches.
  await waitForServerComponentText(page, /Toronto Towers/, 15000);
  await waitForServerComponentText(page, /Montreal Meteors/, 15000);
  log("  game content visible after WebSocket connection");

  await page.close();
}

async function testSameMountNavigation(browserInstance) {
  log("");
  log("=== Test 2: Same-Mount navigation ===");
  const page = await browserInstance.newPage();

  await page.goto(`${baseUrl}/games`, { waitUntil: "domcontentloaded" });

  // Wait for initial content to load
  await waitForServerComponentText(page, /Toronto Towers/);
  await waitForServerComponentText(page, /Montreal Meteors/);
  await page.evaluate(() => {
    window.__browserSmokeMarker = "same-document";
  });
  log("  games page loaded");

  // Change the path attribute to trigger same-Mount navigation.
  // The runtime's on_attribute_change("path", ...) handler dispatches
  // PathChanged, causing the mount to load the new route over the
  // existing WebSocket.
  await page.evaluate(() => {
    const el = document.querySelector("lustre-server-component");
    if (el) el.setAttribute("path", "/standings");
  });

  // Wait for the standings page content to appear.
  await visibleInServerComponent(page, "h1", { hasText: "League table" }).waitFor({
    state: "visible",
    timeout: 10000,
  });

  const marker = await page.evaluate(() => window.__browserSmokeMarker);
  if (marker !== "same-document") {
    throw new Error("same-Mount navigation reloaded the document");
  }
  log("  same-Mount navigation to /standings delivered content");

  await page.close();
}

async function testAdminSignIn(browserInstance) {
  log("");
  log("=== Test 3: Admin sign-in and authorized mount access ===");
  const page = await browserInstance.newPage();

  // Navigating to /admin/games without a session redirects to the sign-in page.
  await page.goto(`${baseUrl}/admin/games`, { waitUntil: "domcontentloaded" });

  // Wait for the sign-in form rendered by the public mount WebSocket.
  await signInCodeInput(page).waitFor({
    state: "visible",
    timeout: 15000,
  });
  log("  sign-in form visible");

  // Fill in the admin sign-in code.
  await signInCodeInput(page).fill("A1Z9Q");

  // Submit the form.
  await page.getByRole("button", { name: "Sign In" }).click();

  // After code verification the server sets a session cookie and redirects
  // to /admin/games. Wait for the admin mount content.
  await visibleInServerComponent(page, "h1", { hasText: "Score desk" }).waitFor({
    state: "visible",
    timeout: 15000,
  });
  log("  admin page loaded after sign-in");

  // Verify the admin WebSocket delivered the games list.
  await visibleInServerComponent(page, "button", { hasText: "+" }).first().waitFor({
    state: "visible",
    timeout: 10000,
  });
  log("  admin games table has score controls");

  await page.close();
}

async function testAdminMutationUpdatesPublicPage(browserInstance) {
  log("");
  log("=== Test 4: Admin mutation updates already-open public page ===");

  // Open the games list on tab A and wait for content.
  const publicPage = await browserInstance.newPage();
  await publicPage.goto(`${baseUrl}/games`, { waitUntil: "domcontentloaded" });
  await waitForServerComponentText(publicPage, /Toronto Towers/);
  await waitForServerComponentText(publicPage, /Montreal Meteors/);

  await waitForServerComponentText(
    publicPage,
    /Montreal Meteors\s*2[\s\S]*Toronto Towers\s*4/,
  );
  log("  public page shows initial score 4 - 2");

  // Open an isolated context (no prior session cookie) and sign in as admin.
  const isolatedCtx = await browserInstance.browser().newContext();
  const adminPage = await isolatedCtx.newPage();
  await adminPage.goto(`${baseUrl}/admin/games`, { waitUntil: "domcontentloaded" });

  // The sign-in form is delivered over the public WebSocket.
  await signInCodeInput(adminPage).waitFor({
    state: "visible",
    timeout: 15000,
  });
  await signInCodeInput(adminPage).fill("A1Z9Q");
  await adminPage.getByRole("button", { name: "Sign In" }).click();
  await visibleInServerComponent(adminPage, "h1", { hasText: "Score desk" }).waitFor({
    state: "visible",
    timeout: 15000,
  });
  await visibleInServerComponent(adminPage, "button", { hasText: "+" }).first().waitFor({
    state: "visible",
    timeout: 10000,
  });
  log("  admin signed in and game list loaded");

  // Click the TOR home "+" button for game 1.
  const torMtlCard = visibleInServerComponent(adminPage, "article.game-card", {
    hasText: "TOR",
  }).filter({ hasText: "MTL" }).last();
  await torMtlCard.locator(".admin-score-row", { hasText: "TOR" })
    .locator(".score", { hasText: "4" })
    .waitFor({ state: "visible", timeout: 10000 });
  await torMtlCard.locator(".admin-score-row", { hasText: "TOR" })
    .locator("button", { hasText: "+" })
    .click();
  await torMtlCard.locator(".admin-score-row", { hasText: "TOR" })
    .locator(".score", { hasText: "5" })
    .waitFor({ state: "visible", timeout: 10000 });
  log("  clicked +1 for TOR in game 1");

  // The broadcast from the admin mutation should reach the public page
  // via its WebSocket connection and update the score in-place to 5 - 2.
  await waitForServerComponentText(
    publicPage,
    /Montreal Meteors\s*2[\s\S]*Toronto Towers\s*5/,
    15000,
  );
  log("  public page updated to score 5 - 2 via broadcast");

  await publicPage.close();
  await adminPage.close();
  await isolatedCtx.close();
}

async function testAdminMutationUpdatesTeamPage(browserInstance) {
  log("");
  log("=== Test 5: Admin mutation updates already-open team page ===");

  const teamPage = await browserInstance.newPage();
  await teamPage.goto(`${baseUrl}/teams/toronto-towers`, { waitUntil: "domcontentloaded" });
  await visibleInServerComponent(teamPage, "h1", { hasText: "Toronto Towers" }).waitFor({
    state: "visible",
    timeout: 15000,
  });
  await waitForServerComponentText(
    teamPage,
    /Montreal Meteors\s*2[\s\S]*Toronto Towers\s*5/,
    15000,
  );
  log("  team page shows current score 5 - 2");

  const isolatedCtx = await browserInstance.browser().newContext();
  const adminPage = await isolatedCtx.newPage();
  await adminPage.goto(`${baseUrl}/admin/games`, { waitUntil: "domcontentloaded" });
  await signInCodeInput(adminPage).waitFor({
    state: "visible",
    timeout: 15000,
  });
  await signInCodeInput(adminPage).fill("A1Z9Q");
  await adminPage.getByRole("button", { name: "Sign In" }).click();
  await visibleInServerComponent(adminPage, "h1", { hasText: "Score desk" }).waitFor({
    state: "visible",
    timeout: 15000,
  });

  const torMtlCard = visibleInServerComponent(adminPage, "article.game-card", {
    hasText: "TOR",
  }).filter({ hasText: "MTL" }).last();
  await torMtlCard.locator(".admin-score-row", { hasText: "TOR" })
    .locator(".score", { hasText: "5" })
    .waitFor({ state: "visible", timeout: 10000 });
  await torMtlCard.locator(".admin-score-row", { hasText: "TOR" })
    .locator("button", { hasText: "+" })
    .click();
  await torMtlCard.locator(".admin-score-row", { hasText: "TOR" })
    .locator(".score", { hasText: "6" })
    .waitFor({ state: "visible", timeout: 10000 });
  log("  clicked +1 for TOR in game 1");

  await waitForServerComponentText(
    teamPage,
    /Montreal Meteors\s*2[\s\S]*Toronto Towers\s*6/,
    15000,
  );
  log("  team page updated to score 6 - 2 via broadcast");

  await teamPage.close();
  await adminPage.close();
  await isolatedCtx.close();
}

async function testDarkModeDeviceCookie(browserInstance) {
  log("");
  log("=== Test 6: Dark mode device cookie ===");
  const page = await browserInstance.newPage();

  await page.goto(`${baseUrl}/games`, { waitUntil: "domcontentloaded" });
  await visibleInServerComponent(page, ".theme-switch").waitFor({
    state: "visible",
    timeout: 10000,
  });

  const before = await page.evaluate(() => document.documentElement.dataset.theme);
  await visibleInServerComponent(page, ".theme-switch").click();

  const after = await page.evaluate(() => document.documentElement.dataset.theme);
  if (after === before) {
    throw new Error("dark mode toggle did not change the document theme");
  }

  // Regression: checkbox checked state must reflect the new theme immediately.
  const checked = await page.evaluate(() => {
    const host = document.querySelector("lustre-server-component");
    const root = host?.shadowRoot;
    if (!root) return null;
    const cb = root.querySelector(".theme-switch input[type='checkbox']");
    return cb ? cb.checked : null;
  });
  if (checked === null) {
    throw new Error("checkbox element not found after click");
  }
  const expectedChecked = after === "dark";
  if (checked !== expectedChecked) {
    throw new Error(
      `checkbox.checked expected ${expectedChecked}, got ${checked} after theme=${after}`,
    );
  }
  log("  checkbox checked state updated immediately");

  const cookie = await page.evaluate(() => document.cookie);
  const expected = after === "dark" ? "dark_mode=1" : "dark_mode=0";
  if (!cookie.includes("_scoreboard_device=") || !cookie.includes(expected)) {
    throw new Error(`device cookie was not updated for ${after} mode: ${cookie}`);
  }

  await page.reload({ waitUntil: "domcontentloaded" });
  await page.waitForFunction((theme) => document.documentElement.dataset.theme === theme, after);
  log("  dark mode persisted through _scoreboard_device");

  await page.close();
}

async function testCssComputedStyles(browserInstance) {
  log("");
  log("=== Test 7: CSS parity - computed style assertions ===");

  // Use an isolated context so previous test cookies (e.g. dark mode from
  // testDarkModeDeviceCookie) do not influence the initial theme.
  const ctx = await browserInstance.browser().newContext();
  const page = await ctx.newPage();

  await page.goto(`${baseUrl}/games`, { waitUntil: "domcontentloaded" });
  await waitForServerComponentText(page, /Toronto Towers/, 15000);

  // 1. Switch computed styles: Oat default is 48x24, padding 0, border-radius full.
  const switchStyle = await page.evaluate(() => {
    const host = document.querySelector("lustre-server-component");
    const root = host?.shadowRoot;
    if (!root) return null;
    const input = root.querySelector(".theme-switch input");
    if (!input) return null;
    const s = getComputedStyle(input);
    return {
      width: s.width,
      height: s.height,
      paddingTop: s.paddingTop,
      paddingRight: s.paddingRight,
      paddingBottom: s.paddingBottom,
      paddingLeft: s.paddingLeft,
      borderRadius: s.borderRadius,
    };
  });

  if (!switchStyle) throw new Error("Could not find theme-switch input element");

  if (switchStyle.width !== "48px" || switchStyle.height !== "24px")
    throw new Error(
      `Switch dimensions expected 48x24, got ${switchStyle.width}x${switchStyle.height}`,
    );
  if (
    switchStyle.paddingTop !== "0px" ||
    switchStyle.paddingRight !== "0px" ||
    switchStyle.paddingBottom !== "0px" ||
    switchStyle.paddingLeft !== "0px"
  )
    throw new Error(
      `Switch padding expected all 0px, got T:${switchStyle.paddingTop} R:${switchStyle.paddingRight} B:${switchStyle.paddingBottom} L:${switchStyle.paddingLeft}`,
    );

  const br = parseFloat(switchStyle.borderRadius);
  if (br < 12)
    throw new Error(
      `Switch border-radius expected >= 12px, got ${br}px (raw: ${switchStyle.borderRadius})`,
    );

  log("  switch OK (48x24, padding 0, border-radius >= 12px)");

  // 2. Dark-mode badge backgrounds.
  // Toggle dark mode from the initial light state.
  await visibleInServerComponent(page, ".theme-switch").click();
  await page.waitForFunction(
    () => document.documentElement.dataset.theme === "dark",
  );

  const darkBadges = await page.evaluate(() => {
    const host = document.querySelector("lustre-server-component");
    const root = host?.shadowRoot;
    if (!root) return {};
    const badges = root.querySelectorAll(".badge");
    const result = {};
    badges.forEach((b) => {
      const s = getComputedStyle(b);
      if (b.classList.contains("live")) result.live = s.backgroundColor;
      if (b.classList.contains("final")) result.final = s.backgroundColor;
    });
    return result;
  });
  log(`  dark badge.live bg: ${darkBadges.live ?? "N/A"}`);
  log(`  dark badge.final bg: ${darkBadges.final ?? "N/A"}`);

  if (darkBadges.live && darkBadges.live !== "rgb(68, 33, 29)")
    throw new Error(
      `dark badge.live expected rgb(68, 33, 29), got ${darkBadges.live}`,
    );
  if (darkBadges.final && darkBadges.final !== "rgb(24, 54, 47)")
    throw new Error(
      `dark badge.final expected rgb(24, 54, 47), got ${darkBadges.final}`,
    );
  log("  dark badge colors OK");

  await page.close();
  await ctx.close();

  // --- Admin page: score-control + secondary button backgrounds ---
  // Use another isolated context, sign in, and test in dark mode.
  const adminCtx = await browserInstance.browser().newContext();
  const adminPage = await adminCtx.newPage();
  await adminPage.goto(`${baseUrl}/admin/games`, { waitUntil: "domcontentloaded" });
  await signInCodeInput(adminPage).waitFor({
    state: "visible",
    timeout: 15000,
  });
  await signInCodeInput(adminPage).fill("A1Z9Q");
  await adminPage.getByRole("button", { name: "Sign In" }).click();
  await visibleInServerComponent(adminPage, "h1", { hasText: "Score desk" }).waitFor({
    state: "visible",
    timeout: 15000,
  });
  await visibleInServerComponent(adminPage, "button", { hasText: "+" }).first().waitFor({
    state: "visible",
    timeout: 10000,
  });

  // Toggle dark mode for admin dark-color assertions.
  await adminPage
    .locator("lustre-server-component")
    .locator(".theme-switch")
    .filter({ visible: true })
    .click();
  await adminPage.waitForFunction(
    () => document.documentElement.dataset.theme === "dark",
  );

  // 3. Score-control button background in dark mode.
  // Admin dark action is --score-action = #2f6fbd = rgb(47, 111, 189).
  await adminPage.waitForFunction(() => {
    const host = document.querySelector("lustre-server-component");
    const root = host?.shadowRoot;
    const btn = root?.querySelector("button.score-control");
    return btn && getComputedStyle(btn).backgroundColor === "rgb(47, 111, 189)";
  });
  const scoreCtrlBg = await adminPage.evaluate(() => {
    const host = document.querySelector("lustre-server-component");
    const root = host?.shadowRoot;
    if (!root) return null;
    const btn = root.querySelector("button.score-control");
    if (!btn) return null;
    return getComputedStyle(btn).backgroundColor;
  });
  log(`  dark score-control bg: ${scoreCtrlBg ?? "N/A"}`);
  if (scoreCtrlBg && scoreCtrlBg !== "rgb(47, 111, 189)")
    throw new Error(
      `dark score-control expected rgb(47, 111, 189), got ${scoreCtrlBg}`,
    );

  // 4. Secondary button background in dark mode.
  // Sibling dark secondary is #101827 = rgb(16, 24, 39).
  const secondaryBg = await adminPage.evaluate(() => {
    const host = document.querySelector("lustre-server-component");
    const root = host?.shadowRoot;
    if (!root) return null;
    const btn = root.querySelector("button.secondary");
    if (!btn) return null;
    return getComputedStyle(btn).backgroundColor;
  });
  log(`  dark button.secondary bg: ${secondaryBg ?? "N/A"}`);
  if (secondaryBg && secondaryBg !== "rgb(16, 24, 39)")
    throw new Error(
      `dark button.secondary expected rgb(16, 24, 39), got ${secondaryBg}`,
    );

  log("  admin dark styles OK");

  await adminPage.close();
  await adminCtx.close();
}

// ---------------------------------------------------------------------------
// Main
// ---------------------------------------------------------------------------

async function main() {
  // Trap signals to guarantee cleanup.
  const trap = async () => {
    await cleanup();
    process.exit(1);
  };
  process.on("SIGINT", trap);
  process.on("SIGTERM", trap);

  let exitCode = 0;

  try {
    // Setup
    buildClient();
    prepareDatabase();
    port = await getFreePort();
    baseUrl = `http://localhost:${port}`;
    await startServer();

    // Launch browser
    browser = await chromium.launch({ headless: true });
    const context = await browser.newContext();

    // Run tests
    await testPublicPageLoads(context);
    await testSameMountNavigation(context);
    await testAdminSignIn(context);
    await testAdminMutationUpdatesPublicPage(context);
    await testAdminMutationUpdatesTeamPage(context);
    await testDarkModeDeviceCookie(context);
    await testCssComputedStyles(context);

    log("");
    log("========================================");
    log("  ALL BROWSER SMOKE TESTS PASSED");
    log("========================================");
  } catch (err) {
    log(`FAILED: ${err.message}`);
    console.error(err);
    exitCode = 1;
  } finally {
    await cleanup();
    process.exit(exitCode);
  }
}

main();
