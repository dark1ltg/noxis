#!/usr/bin/env node
// Generates all Noxis PNG/SVG branding assets via local headless Chrome CDP:
// - defaults/branding/{noxis-logo-512.png,noxis-logo-86.png,noxis-start-here.svg,noxis-wallpaper.png}
// - defaults/plymouth/noxis-logo/{throbber-0001..0032.png,preview.png}
// - defaults/calamares/branding/noxis/{logo.png,icon.png,welcome.png,welcome-oem.png,01..07-*.png}

import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(__dirname, "..");
const CDP_HTTP = process.env.CDP_URL || "http://127.0.0.1:9399";

const BRAND_DIR = path.join(ROOT, "defaults/branding");
const PLYMOUTH_DIR = path.join(ROOT, "defaults/plymouth/noxis-logo");
const CALA_DIR = path.join(ROOT, "defaults/calamares/branding/noxis");

fs.mkdirSync(BRAND_DIR, { recursive: true });
fs.mkdirSync(PLYMOUTH_DIR, { recursive: true });
fs.mkdirSync(CALA_DIR, { recursive: true });

// 1. Write crisp start-here SVG (symbolic/luminous Noxis N for Kickoff & places)
const startHereSvg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" width="64" height="64">
  <defs>
    <linearGradient id="noxisGrad" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#38d9ff"/>
      <stop offset="100%" stop-color="#1b8ef2"/>
    </linearGradient>
  </defs>
  <rect x="4" y="4" width="56" height="56" rx="14" fill="#0d1421" stroke="url(#noxisGrad)" stroke-width="3"/>
  <path d="M18 46V18h7l14 18V18h7v28h-7L25 28v18h-7z" fill="url(#noxisGrad)"/>
</svg>
`;
fs.writeFileSync(path.join(BRAND_DIR, "noxis-start-here.svg"), startHereSvg);

// Helper: Noxis emblem inline SVG at arbitrary size + glow
function noxisEmblemSvg(size, glowOpacity = 0.45, borderWidth = 4) {
  return `
  <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 128 128" width="${size}" height="${size}" style="filter: drop-shadow(0 0 ${Math.round(size * 0.14)}px rgba(46,207,255,${glowOpacity}));">
    <defs>
      <linearGradient id="bg_${size}" x1="0" y1="0" x2="1" y2="1">
        <stop offset="0%" stop-color="#121a29"/>
        <stop offset="100%" stop-color="#090e17"/>
      </linearGradient>
      <linearGradient id="ac_${size}" x1="0" y1="0" x2="1" y2="1">
        <stop offset="0%" stop-color="#4de0ff"/>
        <stop offset="100%" stop-color="#1b8ef2"/>
      </linearGradient>
    </defs>
    <rect x="6" y="6" width="116" height="116" rx="26" fill="url(#bg_${size})" stroke="url(#ac_${size})" stroke-width="${borderWidth}"/>
    <path d="M36 92V36h13l30 37V36h13v56H79L49 55v37H36z" fill="url(#ac_${size})"/>
  </svg>`;
}

const FONT_STACK = `'Ubuntu', 'Arimo', 'Noto Sans', 'DejaVu Sans', system-ui, sans-serif`;
const MONO_STACK = `'Ubuntu Mono', 'JetBrains Mono', 'Cousine', monospace`;

// Connect to Chrome CDP and open a temporary target tab
async function createCdpSession() {
  const res = await fetch(`${CDP_HTTP}/json/new?about:blank`, { method: "PUT" }).catch(async () =>
    fetch(`${CDP_HTTP}/json/new?about:blank`)
  );
  const target = await res.json();
  const ws = new WebSocket(target.webSocketDebuggerUrl);
  await new Promise((resolve, reject) => {
    ws.addEventListener("open", resolve);
    ws.addEventListener("error", reject);
  });
  let seq = 1;
  const send = (method, params = {}) =>
    new Promise((resolve, reject) => {
      const id = seq++;
      const handler = (ev) => {
        const msg = JSON.parse(ev.data);
        if (msg.id === id) {
          ws.removeEventListener("message", handler);
          if (msg.error) reject(new Error(`${method}: ${msg.error.message}`));
          else resolve(msg.result);
        }
      };
      ws.addEventListener("message", handler);
      ws.send(JSON.stringify({ id, method, params }));
    });
  await send("Page.enable");
  return {
    send,
    async close() {
      ws.close();
      await fetch(`${CDP_HTTP}/json/close/${target.id}`).catch(() => {});
    },
  };
}

async function renderPng(cdp, { width, height, html, outPath, transparent = false }) {
  await cdp.send("Emulation.setDeviceMetricsOverride", {
    width,
    height,
    deviceScaleFactor: 1,
    mobile: false,
  });
  if (transparent) {
    await cdp.send("Emulation.setDefaultBackgroundColorOverride", {
      color: { r: 0, g: 0, b: 0, a: 0 },
    });
  } else {
    await cdp.send("Emulation.setDefaultBackgroundColorOverride", {
      color: { r: 0, g: 0, b: 0, a: 1 },
    });
  }
  await cdp.send("Page.setDocumentContent", {
    frameId: (await cdp.send("Page.getFrameTree")).frameTree.frame.id,
    html,
  });
  // Wait a tick for fonts & SVG layout
  await cdp.send("Runtime.evaluate", {
    expression: "document.fonts.ready.then(() => new Promise(r => requestAnimationFrame(() => requestAnimationFrame(r))))",
    awaitPromise: true,
  });
  const shot = await cdp.send("Page.captureScreenshot", {
    format: "png",
    fromSurface: true,
    clip: { x: 0, y: 0, width, height, scale: 1 },
  });
  fs.writeFileSync(outPath, Buffer.from(shot.data, "base64"));
}

// Shared slide wrapper (1920x1080)
function slideShell({ stepNum, stepLabel, title, accentWord, subtitle, bodyHtml }) {
  return `<!doctype html>
<html>
<head>
<meta charset="utf-8">
<style>
  * { box-sizing: border-box; margin: 0; padding: 0; }
  body {
    width: 1920px; height: 1080px; overflow: hidden;
    font-family: ${FONT_STACK};
    color: #eef4ff;
    background:
      radial-gradient(920px 680px at 84% 16%, rgba(46,207,255,0.16), transparent 65%),
      radial-gradient(760px 560px at 14% 88%, rgba(27,142,242,0.14), transparent 65%),
      linear-gradient(135deg, #070b12 0%, #0d1524 52%, #0a101c 100%);
    position: relative;
  }
  .grid-bg {
    position: absolute; inset: 0;
    background-image:
      linear-gradient(rgba(46,207,255,0.035) 1px, transparent 1px),
      linear-gradient(90deg, rgba(46,207,255,0.035) 1px, transparent 1px);
    background-size: 64px 64px;
    mask-image: radial-gradient(ellipse at center, black 40%, transparent 92%);
  }
  .wrap {
    position: relative; z-index: 2;
    width: 100%; height: 100%;
    padding: 72px 96px 68px;
    display: flex; flex-direction: column; justify-content: space-between;
  }
  .topbar {
    display: flex; align-items: center; justify-content: space-between;
  }
  .brand-pill {
    display: flex; align-items: center; gap: 16px;
  }
  .brand-word {
    font-size: 26px; font-weight: 700; letter-spacing: 0.16em;
    color: #f1f6ff;
  }
  .brand-ver {
    font-size: 16px; font-weight: 600; color: #2ecfff;
    background: rgba(46,207,255,0.12);
    border: 1px solid rgba(46,207,255,0.32);
    padding: 6px 14px; border-radius: 999px;
    letter-spacing: 0.04em;
  }
  .step-tag {
    font-family: ${MONO_STACK};
    font-size: 18px; color: #8ea4c8;
    letter-spacing: 0.08em; text-transform: uppercase;
  }
  .step-tag b { color: #2ecfff; }
  .main {
    flex: 1; display: grid; grid-template-columns: 1.02fr 1fr; gap: 68px;
    align-items: center; padding: 26px 0;
  }
  .copy h1 {
    font-size: 62px; font-weight: 800; line-height: 1.08;
    letter-spacing: -0.025em; margin-bottom: 24px; color: #f8fbff;
  }
  .copy h1 span {
    background: linear-gradient(90deg, #4de0ff 0%, #1b8ef2 100%);
    -webkit-background-clip: text; color: transparent;
  }
  .copy .lead {
    font-size: 25px; line-height: 1.5; color: #b5c6e0; margin-bottom: 34px;
  }
  .bullets { display: flex; flex-direction: column; gap: 18px; }
  .bullet {
    display: flex; align-items: flex-start; gap: 16px;
    background: rgba(17,26,42,0.72);
    border: 1px solid rgba(110,160,220,0.16);
    border-radius: 16px; padding: 18px 22px;
  }
  .b-dot {
    width: 12px; height: 12px; border-radius: 50%; flex-shrink: 0;
    margin-top: 9px;
    background: linear-gradient(135deg, #4de0ff, #1b8ef2);
    box-shadow: 0 0 12px rgba(46,207,255,0.7);
  }
  .bullet strong { display: block; font-size: 22px; color: #f3f7ff; margin-bottom: 4px; }
  .bullet p { font-size: 18px; line-height: 1.42; color: #9ab0d1; }
  .visual-card {
    background: linear-gradient(180deg, rgba(18,28,46,0.94), rgba(11,17,29,0.96));
    border: 1px solid rgba(46,207,255,0.24);
    border-radius: 26px;
    padding: 32px;
    box-shadow: 0 28px 80px rgba(0,0,0,0.55), inset 0 1px 0 rgba(255,255,255,0.06);
  }
  .footer {
    display: flex; align-items: center; justify-content: space-between;
    border-top: 1px solid rgba(140,175,220,0.14);
    padding-top: 22px; font-size: 17px; color: #7e94b8;
  }
  .dots { display: flex; gap: 10px; }
  .dot {
    width: 10px; height: 10px; border-radius: 999px;
    background: rgba(140,175,220,0.24);
  }
  .dot.active {
    width: 34px;
    background: linear-gradient(90deg, #4de0ff, #1b8ef2);
  }
</style>
</head>
<body>
  <div class="grid-bg"></div>
  <div class="wrap">
    <div class="topbar">
      <div class="brand-pill">
        ${noxisEmblemSvg(48, 0.35, 5)}
        <div class="brand-word">NOXIS</div>
        <div class="brand-ver">26.04.1 LTS</div>
      </div>
      <div class="step-tag"><b>0${stepNum}</b> / 07 &nbsp;&bull;&nbsp; ${stepLabel}</div>
    </div>
    <div class="main">
      <div class="copy">
        <h1>${title} <span>${accentWord}</span></h1>
        <p class="lead">${subtitle}</p>
        ${bodyHtml.left}
      </div>
      <div>
        ${bodyHtml.right}
      </div>
    </div>
    <div class="footer">
      <div>Noxis Linux &mdash; APT-first KDE Plasma 6 desktop built on Ubuntu 26.04 LTS</div>
      <div class="dots">
        ${[1,2,3,4,5,6,7].map(i => `<div class="dot ${i === stepNum ? "active" : ""}"></div>`).join("")}
      </div>
    </div>
  </div>
</body>
</html>`;
}

async function main() {
  const cdp = await createCdpSession();
  try {
    console.log("Rendering core logos & avatar...");
    // 1. 512x512 logo (icon.png, .face, pixmaps/noxis-logo.png)
    await renderPng(cdp, {
      width: 512,
      height: 512,
      transparent: true,
      outPath: path.join(BRAND_DIR, "noxis-logo-512.png"),
      html: `<!doctype html><html><body style="margin:0;width:512px;height:512px;display:flex;align-items:center;justify-content:center;background:transparent;">${noxisEmblemSvg(460, 0.25, 4)}</body></html>`,
    });
    fs.copyFileSync(path.join(BRAND_DIR, "noxis-logo-512.png"), path.join(CALA_DIR, "icon.png"));

    // 2. 86x86 Calamares sidebar logo
    await renderPng(cdp, {
      width: 86,
      height: 86,
      transparent: true,
      outPath: path.join(BRAND_DIR, "noxis-logo-86.png"),
      html: `<!doctype html><html><body style="margin:0;width:86px;height:86px;display:flex;align-items:center;justify-content:center;background:transparent;">${noxisEmblemSvg(78, 0.22, 5)}</body></html>`,
    });
    fs.copyFileSync(path.join(BRAND_DIR, "noxis-logo-86.png"), path.join(CALA_DIR, "logo.png"));

    // 3. Calamares welcome.png & welcome-oem.png (800x300 transparent)
    const welcomeHtml = (oem) => `<!doctype html><html><body style="margin:0;width:800px;height:300px;display:flex;align-items:center;justify-content:center;background:transparent;font-family:${FONT_STACK};">
      <div style="display:flex;align-items:center;gap:34px;padding:30px 48px;border-radius:28px;background:linear-gradient(135deg,#0d1422 0%,#132036 100%);border:1.5px solid rgba(46,207,255,0.42);box-shadow:0 18px 46px rgba(0,0,0,0.45);">
        ${noxisEmblemSvg(136, 0.42, 4)}
        <div>
          <div style="font-size:66px;font-weight:800;letter-spacing:0.12em;color:#f5f9ff;line-height:1;">NOXIS</div>
          <div style="margin-top:10px;font-size:22px;font-weight:600;color:#4de0ff;letter-spacing:0.06em;">${oem ? "26.04.1 LTS &bull; OEM SETUP" : "26.04.1 LTS &bull; RESOLUTE"}</div>
          <div style="margin-top:8px;font-size:17px;color:#9eb5d6;">APT-first Plasma 6 &bull; Side Panel &bull; Zero Snap</div>
        </div>
      </div>
    </body></html>`;
    await renderPng(cdp, { width: 800, height: 300, transparent: true, outPath: path.join(CALA_DIR, "welcome.png"), html: welcomeHtml(false) });
    await renderPng(cdp, { width: 800, height: 300, transparent: true, outPath: path.join(CALA_DIR, "welcome-oem.png"), html: welcomeHtml(true) });

    // 4. Plymouth boot splash: 32 smooth glowing pulse frames (280x140 RGBA) + preview (1280x800)
    console.log("Rendering 32 Plymouth boot splash frames...");
    for (let i = 1; i <= 32; i++) {
      const phase = ((i - 1) / 32) * Math.PI * 2;
      // Smooth glow pulse: 0.15 -> 0.85 -> 0.15
      const pulse = 0.5 - 0.5 * Math.cos(phase);
      const glow = (0.12 + 0.68 * pulse).toFixed(3);
      const barW = Math.round(48 + 132 * pulse);
      const textAlpha = (0.72 + 0.28 * pulse).toFixed(3);
      const fname = `throbber-${String(i).padStart(4, "0")}.png`;
      await renderPng(cdp, {
        width: 360,
        height: 150,
        transparent: true,
        outPath: path.join(PLYMOUTH_DIR, fname),
        html: `<!doctype html><html><body style="margin:0;width:360px;height:150px;background:transparent;display:flex;flex-direction:column;align-items:center;justify-content:center;font-family:${FONT_STACK};">
          <div style="display:flex;align-items:center;gap:18px;">
            ${noxisEmblemSvg(64, Number(glow), 4)}
            <div style="font-size:44px;font-weight:700;letter-spacing:0.18em;color:rgba(240,248,255,${textAlpha});text-shadow:0 0 ${Math.round(6 + 18 * pulse)}px rgba(46,207,255,${glow});">NOXIS</div>
          </div>
          <div style="margin-top:18px;width:220px;height:3px;border-radius:999px;background:rgba(255,255,255,0.12);overflow:hidden;display:flex;justify-content:center;">
            <div style="width:${barW}px;height:100%;border-radius:999px;background:linear-gradient(90deg,transparent,#2ecfff,#7ee8ff,#2ecfff,transparent);box-shadow:0 0 12px rgba(46,207,255,${glow});"></div>
          </div>
        </body></html>`,
      });
    }

    await renderPng(cdp, {
      width: 1280,
      height: 800,
      transparent: false,
      outPath: path.join(PLYMOUTH_DIR, "preview.png"),
      html: `<!doctype html><html><body style="margin:0;width:1280px;height:800px;background:#000;display:flex;flex-direction:column;align-items:center;justify-content:center;font-family:${FONT_STACK};">
        <div style="display:flex;align-items:center;gap:28px;">
          ${noxisEmblemSvg(104, 0.55, 4)}
          <div style="font-size:74px;font-weight:700;letter-spacing:0.18em;color:#f0f8ff;text-shadow:0 0 24px rgba(46,207,255,0.55);">NOXIS</div>
        </div>
        <div style="margin-top:32px;width:240px;height:4px;border-radius:999px;background:rgba(255,255,255,0.12);display:flex;justify-content:center;">
          <div style="width:150px;height:100%;border-radius:999px;background:linear-gradient(90deg,transparent,#2ecfff,#7ee8ff,#2ecfff,transparent);box-shadow:0 0 14px rgba(46,207,255,0.75);"></div>
        </div>
      </body></html>`,
    });

    // 5. SDDM dark Noxis background (1920x1080)
    console.log("Rendering Noxis SDDM / login wallpaper...");
    await renderPng(cdp, {
      width: 1920,
      height: 1080,
      transparent: false,
      outPath: path.join(BRAND_DIR, "noxis-login-bg.png"),
      html: `<!doctype html><html><body style="margin:0;width:1920px;height:1080px;background:
        radial-gradient(1100px 760px at 78% 22%, rgba(46,207,255,0.18), transparent 64%),
        radial-gradient(900px 680px at 18% 82%, rgba(27,142,242,0.16), transparent 64%),
        radial-gradient(600px 500px at 50% 45%, rgba(20,38,70,0.45), transparent 70%),
        linear-gradient(145deg, #060910 0%, #0d1626 50%, #080d17 100%);
        position:relative;overflow:hidden;">
        <div style="position:absolute;inset:0;background-image:radial-gradient(rgba(255,255,255,0.14) 1px, transparent 1px);background-size:96px 96px;opacity:0.25;"></div>
        <div style="position:absolute;right:68px;bottom:48px;display:flex;align-items:center;gap:14px;opacity:0.75;font-family:${FONT_STACK};">
          ${noxisEmblemSvg(40, 0.3, 5)}
          <span style="font-size:22px;font-weight:700;letter-spacing:0.18em;color:#d6e7ff;">NOXIS</span>
        </div>
      </body></html>`,
    });

    // 6. Calamares 7 feature-highlight slides (1920x1080)
    console.log("Rendering 7 Calamares feature-highlight slides...");

    const slides = [
      {
        file: "01-welcome-noxis.png",
        stepNum: 1,
        stepLabel: "WELCOME",
        title: "Welcome to",
        accentWord: "Noxis 26.04",
        subtitle: "A calm, APT-first KDE Plasma 6 desktop crafted for speed, clarity, and everyday flow — with zero Snap clutter out of the box.",
        bodyHtml: {
          left: `<div class="bullets">
            <div class="bullet"><div class="b-dot"></div><div><strong>Side-Oriented Control</strong><p>Reach Wi-Fi, Bluetooth, Audio, Night Light, and Power from one right-edge slide-over panel.</p></div></div>
            <div class="bullet"><div class="b-dot"></div><div><strong>Opinionated, Native App Defaults</strong><p>Vivaldi, AppGrid, Meridian, Cinelerra-GG, Calligra, VLC, and HomeBank — all native .deb packages.</p></div></div>
            <div class="bullet"><div class="b-dot"></div><div><strong>Ubuntu 26.04 LTS Foundation</strong><p>Long-term stability and hardware compatibility with full Plasma 6 Wayland performance.</p></div></div>
          </div>`,
          right: `<div class="visual-card" style="padding:44px;text-align:center;">
            <div style="display:flex;justify-content:center;margin-bottom:28px;">${noxisEmblemSvg(176, 0.55, 4)}</div>
            <div style="font-size:52px;font-weight:800;letter-spacing:0.18em;color:#f5f9ff;">NOXIS</div>
            <div style="margin-top:10px;font-size:20px;color:#4de0ff;font-weight:600;letter-spacing:0.08em;">NIGHT-SKY PLASMA &bull; 26.04.1 LTS</div>
            <div style="margin-top:34px;display:grid;grid-template-columns:repeat(3,1fr);gap:14px;">
              <div style="background:rgba(46,207,255,0.08);border:1px solid rgba(46,207,255,0.22);border-radius:14px;padding:16px;">
                <div style="font-size:26px;font-weight:800;color:#4de0ff;">APT</div>
                <div style="font-size:15px;color:#9ab0d1;margin-top:4px;">Native First</div>
              </div>
              <div style="background:rgba(46,207,255,0.08);border:1px solid rgba(46,207,255,0.22);border-radius:14px;padding:16px;">
                <div style="font-size:26px;font-weight:800;color:#4de0ff;">Plasma 6</div>
                <div style="font-size:15px;color:#9ab0d1;margin-top:4px;">Wayland Ready</div>
              </div>
              <div style="background:rgba(46,207,255,0.08);border:1px solid rgba(46,207,255,0.22);border-radius:14px;padding:16px;">
                <div style="font-size:26px;font-weight:800;color:#4de0ff;">0 Snaps</div>
                <div style="font-size:15px;color:#9ab0d1;margin-top:4px;">Clean Base</div>
              </div>
            </div>
          </div>`,
        },
      },
      {
        file: "02-side-panel.png",
        stepNum: 2,
        stepLabel: "SIDE PANEL",
        title: "The Noxis",
        accentWord: "Side Panel",
        subtitle: "Skip hunting through nested settings windows. Slide out the Deepin-inspired right-edge Control Center whenever you need quick adjustments.",
        bodyHtml: {
          left: `<div class="bullets">
            <div class="bullet"><div class="b-dot"></div><div><strong>Raven-Style Home &amp; Quick Toggles</strong><p>Glance at your calendar and notifications, or flip Wi-Fi, Bluetooth, Night Light, and Do Not Disturb in a single click.</p></div></div>
            <div class="bullet"><div class="b-dot"></div><div><strong>Three Instant Ways to Open</strong><p>Click the Side Shell button on the left panel, press <b>Meta+A</b>, or nudge the bottom-right hot corner.</p></div></div>
            <div class="bullet"><div class="b-dot"></div><div><strong>Plasma Stays Authoritative</strong><p>Every toggle talks directly to native Plasma services — hit <b>Advanced</b> anytime to open full System Settings.</p></div></div>
          </div>`,
          right: `<div class="visual-card" style="padding:24px;">
            <!-- Mockup of Desktop + Right Side Shell -->
            <div style="background:#080d16;border-radius:18px;border:1px solid rgba(255,255,255,0.08);overflow:hidden;height:560px;display:flex;position:relative;">
              <!-- Left 40px Noxis panel -->
              <div style="width:44px;background:#0d1422;border-right:1px solid rgba(46,207,255,0.18);display:flex;flex-direction:column;align-items:center;justify-content:space-between;padding:14px 0;">
                <div style="display:flex;flex-direction:column;gap:12px;align-items:center;">
                  ${noxisEmblemSvg(26, 0.3, 6)}
                  <div style="width:22px;height:22px;border-radius:6px;background:rgba(255,255,255,0.12);"></div>
                  <div style="width:22px;height:22px;border-radius:6px;background:rgba(255,255,255,0.12);"></div>
                  <div style="width:22px;height:22px;border-radius:6px;background:rgba(46,207,255,0.28);border:1px solid #2ecfff;"></div>
                </div>
                <div style="display:flex;flex-direction:column;gap:8px;align-items:center;">
                  <div style="width:24px;height:24px;border-radius:8px;background:#1b8ef2;"></div>
                  <div style="font-size:10px;color:#9ab0d1;font-family:${MONO_STACK};">19:40</div>
                </div>
              </div>
              <!-- Desktop area -->
              <div style="flex:1;background:radial-gradient(circle at 30% 35%, rgba(46,207,255,0.16), transparent 60%), linear-gradient(145deg,#0b1322,#080d17);padding:26px;display:flex;flex-direction:column;justify-content:flex-end;">
                <div style="font-size:14px;color:#6e88b0;font-family:${MONO_STACK};">Meta+A &bull; Bottom-Right Corner</div>
              </div>
              <!-- Right Side Shell panel -->
              <div style="width:390px;background:#111927;border-left:1.5px solid rgba(46,207,255,0.38);display:flex;">
                <!-- Content pane -->
                <div style="flex:1;padding:20px;display:flex;flex-direction:column;gap:14px;">
                  <div style="display:flex;justify-content:space-between;align-items:center;">
                    <div style="font-size:19px;font-weight:700;color:#f3f7ff;">Home</div>
                    <div style="font-size:12px;color:#4de0ff;background:rgba(46,207,255,0.14);padding:4px 10px;border-radius:999px;">Control Center</div>
                  </div>
                  <div style="display:grid;grid-template-columns:1fr 1fr;gap:10px;">
                    <div style="background:rgba(46,207,255,0.18);border:1px solid rgba(46,207,255,0.45);border-radius:12px;padding:12px;">
                      <div style="font-size:13px;font-weight:700;color:#fff;">Wi-Fi</div>
                      <div style="font-size:11px;color:#8be9ff;margin-top:2px;">Connected</div>
                    </div>
                    <div style="background:rgba(46,207,255,0.18);border:1px solid rgba(46,207,255,0.45);border-radius:12px;padding:12px;">
                      <div style="font-size:13px;font-weight:700;color:#fff;">Bluetooth</div>
                      <div style="font-size:11px;color:#8be9ff;margin-top:2px;">Active</div>
                    </div>
                    <div style="background:rgba(255,255,255,0.05);border:1px solid rgba(255,255,255,0.1);border-radius:12px;padding:12px;">
                      <div style="font-size:13px;font-weight:700;color:#dbe7fa;">Night Light</div>
                      <div style="font-size:11px;color:#7f95b8;margin-top:2px;">Warm 4500K</div>
                    </div>
                    <div style="background:rgba(255,255,255,0.05);border:1px solid rgba(255,255,255,0.1);border-radius:12px;padding:12px;">
                      <div style="font-size:13px;font-weight:700;color:#dbe7fa;">Do Not Disturb</div>
                      <div style="font-size:11px;color:#7f95b8;margin-top:2px;">Off</div>
                    </div>
                  </div>
                  <div style="background:rgba(255,255,255,0.04);border:1px solid rgba(255,255,255,0.08);border-radius:12px;padding:14px;">
                    <div style="display:flex;justify-content:space-between;font-size:12px;color:#b8c9e4;margin-bottom:8px;"><span>Volume</span><span>74%</span></div>
                    <div style="height:6px;background:rgba(255,255,255,0.12);border-radius:999px;"><div style="width:74%;height:100%;background:linear-gradient(90deg,#4de0ff,#1b8ef2);border-radius:999px;"></div></div>
                    <div style="display:flex;justify-content:space-between;font-size:12px;color:#b8c9e4;margin:14px 0 8px;"><span>Brightness</span><span>85%</span></div>
                    <div style="height:6px;background:rgba(255,255,255,0.12);border-radius:999px;"><div style="width:85%;height:100%;background:linear-gradient(90deg,#4de0ff,#1b8ef2);border-radius:999px;"></div></div>
                  </div>
                  <div style="background:rgba(255,255,255,0.04);border:1px solid rgba(255,255,255,0.08);border-radius:12px;padding:12px 14px;">
                    <div style="font-size:12px;color:#8ea4c8;margin-bottom:6px;">Power Profile</div>
                    <div style="display:flex;gap:6px;">
                      <div style="flex:1;text-align:center;font-size:11px;padding:6px;border-radius:8px;background:rgba(255,255,255,0.06);color:#9ab0d1;">Saver</div>
                      <div style="flex:1;text-align:center;font-size:11px;padding:6px;border-radius:8px;background:#1b8ef2;color:#fff;font-weight:700;">Balanced</div>
                      <div style="flex:1;text-align:center;font-size:11px;padding:6px;border-radius:8px;background:rgba(255,255,255,0.06);color:#9ab0d1;">Perf</div>
                    </div>
                  </div>
                  <div style="margin-top:auto;text-align:center;padding:11px;border-radius:11px;background:rgba(46,207,255,0.12);border:1px solid rgba(46,207,255,0.32);font-size:13px;font-weight:700;color:#4de0ff;">
                    Open Advanced System Settings &rarr;
                  </div>
                </div>
                <!-- Cyan Icon Rail -->
                <div style="width:52px;background:#0c1320;border-left:1px solid rgba(255,255,255,0.08);display:flex;flex-direction:column;align-items:center;padding:18px 0;gap:14px;">
                  <div style="width:32px;height:32px;border-radius:10px;background:linear-gradient(135deg,#4de0ff,#1b8ef2);display:flex;align-items:center;justify-content:center;font-size:13px;font-weight:800;color:#06101c;">H</div>
                  <div style="width:32px;height:32px;border-radius:10px;background:rgba(46,207,255,0.12);color:#4de0ff;display:flex;align-items:center;justify-content:center;font-size:12px;font-weight:700;">Wi</div>
                  <div style="width:32px;height:32px;border-radius:10px;background:rgba(46,207,255,0.12);color:#4de0ff;display:flex;align-items:center;justify-content:center;font-size:12px;font-weight:700;">BT</div>
                  <div style="width:32px;height:32px;border-radius:10px;background:rgba(46,207,255,0.12);color:#4de0ff;display:flex;align-items:center;justify-content:center;font-size:12px;font-weight:700;">Au</div>
                  <div style="width:32px;height:32px;border-radius:10px;background:rgba(46,207,255,0.12);color:#4de0ff;display:flex;align-items:center;justify-content:center;font-size:12px;font-weight:700;">Ap</div>
                  <div style="width:32px;height:32px;border-radius:10px;background:rgba(46,207,255,0.12);color:#4de0ff;display:flex;align-items:center;justify-content:center;font-size:12px;font-weight:700;">Pw</div>
                </div>
              </div>
            </div>
          </div>`,
        },
      },
      {
        file: "03-why-appgrid.png",
        stepNum: 3,
        stepLabel: "WHY APPGRID",
        title: "Why",
        accentWord: "AppGrid?",
        subtitle: "Software discovery should feel instant — not heavy or Snap-steered. Noxis ships AppGrid, a lightweight Qt 6 screenshot-first software store.",
        bodyHtml: {
          left: `<div class="bullets">
            <div class="bullet"><div class="b-dot"></div><div><strong>Screenshot-First Visual Grid</strong><p>Decide at a glance with real AppStream screenshots, short summaries, category chips, ODRS star ratings, and one-click System Updates.</p></div></div>
            <div class="bullet"><div class="b-dot"></div><div><strong>APT Default, Optional Flathub — One Card Per App</strong><p>Native .deb packages come first. Turn on Flatpak in Settings anytime and AppGrid still shows one card per app, picking the newer build automatically.</p></div></div>
            <div class="bullet"><div class="b-dot"></div><div><strong>Zero Snap Clutter, Clean Fallback Tools</strong><p>Stays out of your way once installed — paired with Snap-free Plasma Discover and GDebi for local .deb files.</p></div></div>
          </div>`,
          right: `<div class="visual-card" style="padding:26px;">
            <div style="background:#0a101b;border:1px solid rgba(46,207,255,0.22);border-radius:18px;padding:22px;">
              <!-- AppGrid mockup header -->
              <div style="display:flex;align-items:center;justify-content:space-between;margin-bottom:18px;">
                <div style="display:flex;align-items:center;gap:12px;">
                  <div style="width:36px;height:36px;border-radius:10px;background:linear-gradient(135deg,#4de0ff,#1b8ef2);display:grid;grid-template-columns:1fr 1fr;gap:3px;padding:8px;">
                    <div style="background:#071220;border-radius:2px;"></div><div style="background:#071220;border-radius:2px;"></div>
                    <div style="background:#071220;border-radius:2px;"></div><div style="background:#071220;border-radius:2px;"></div>
                  </div>
                  <div>
                    <div style="font-size:20px;font-weight:700;color:#fff;">AppGrid</div>
                    <div style="font-size:12px;color:#7e98be;">Lightweight Qt 6 Store &bull; APT + optional Flathub</div>
                  </div>
                </div>
                <div style="background:#131f33;border:1px solid rgba(46,207,255,0.32);border-radius:10px;padding:8px 16px;font-size:14px;color:#9eb8dd;width:260px;">
                  Search apps...
                </div>
              </div>
              <!-- Category pills -->
              <div style="display:flex;gap:8px;margin-bottom:18px;font-size:13px;">
                <div style="padding:6px 14px;border-radius:999px;background:#1b8ef2;color:#fff;font-weight:700;">Browse by Category</div>
                <div style="padding:6px 14px;border-radius:999px;background:rgba(255,255,255,0.06);color:#9eb5d6;">Graphics</div>
                <div style="padding:6px 14px;border-radius:999px;background:rgba(255,255,255,0.06);color:#9eb5d6;">Audio &amp; Video</div>
                <div style="padding:6px 14px;border-radius:999px;background:rgba(255,255,255,0.06);color:#9eb5d6;">Installed</div>
                <div style="padding:6px 14px;border-radius:999px;background:rgba(46,207,255,0.16);color:#4de0ff;font-weight:700;">Update System</div>
              </div>
              <!-- Card grid -->
              <div style="display:grid;grid-template-columns:1fr 1fr;gap:14px;">
                ${[
                  ["VLC Media Player", "Video & Audio", "4.9 ★", "Installed", "#2ecfff"],
                  ["Krita Studio", "Digital Painting", "4.8 ★", "Install", "#38bdf8"],
                  ["OBS Studio", "Streaming & Capture", "4.9 ★", "Install", "#60a5fa"],
                  ["Inkscape", "Vector Design", "4.8 ★", "Install", "#22d3ee"],
                  ["Blender 3D", "3D Modeling", "4.9 ★", "Install", "#38bdf8"],
                  ["HomeBank", "Personal Finance", "4.7 ★", "Installed", "#2ecfff"],
                ].map(([name, cat, rating, btn, col]) => `
                  <div style="background:rgba(255,255,255,0.04);border:1px solid rgba(255,255,255,0.08);border-radius:14px;padding:15px;display:flex;flex-direction:column;gap:8px;">
                    <div style="display:flex;justify-content:space-between;align-items:center;">
                      <div style="font-size:16px;font-weight:700;color:#f3f8ff;">${name}</div>
                      <div style="font-size:12px;color:#fbbf24;font-weight:700;">${rating}</div>
                    </div>
                    <div style="display:flex;justify-content:space-between;align-items:center;">
                      <div style="font-size:13px;color:#8aa2c6;">${cat}</div>
                      <div style="font-size:12px;font-weight:700;padding:4px 10px;border-radius:8px;background:${btn === "Installed" ? "rgba(46,207,255,0.16)" : "rgba(27,142,242,0.28)"};color:${col};">${btn}</div>
                    </div>
                  </div>
                `).join("")}
              </div>
            </div>
          </div>`,
        },
      },
      {
        file: "04-app-choices.png",
        stepNum: 4,
        stepLabel: "APP CHOICES",
        title: "Curated",
        accentWord: "App Choices",
        subtitle: "Every default app in Noxis is chosen deliberately for responsiveness, Plasma integration, and zero bloat — replacing sluggish stock picks.",
        bodyHtml: {
          left: `<div class="bullets">
            <div class="bullet"><div class="b-dot"></div><div><strong>Vivaldi Browser (Native APT Repo)</strong><p>Replaces Snap Firefox with a fast, power-user browser featuring vertical tabs, workspaces, and built-in ad &amp; tracker controls.</p></div></div>
            <div class="bullet"><div class="b-dot"></div><div><strong>Meridian &amp; Cinelerra-GG</strong><p>Chart your local music library like stars with Meridian (100% offline mood map), and edit video natively with Cinelerra-GG Infinity.</p></div></div>
            <div class="bullet"><div class="b-dot"></div><div><strong>Calligra, VLC, HomeBank &amp; KDE Core</strong><p>Plasma-native Calligra replaces LibreOffice, joined by VLC + Mint-style codecs, HomeBank, GDebi, Dolphin, and Konsole.</p></div></div>
          </div>`,
          right: `<div class="visual-card" style="padding:28px;">
            <div style="display:grid;grid-template-columns:1fr 1fr;gap:16px;">
              ${[
                ["Vivaldi", "Web Browser", "Native .deb • Workspaces & vertical tabs", "#ef4444"],
                ["Meridian", "Local Music Player", "Mood-map night sky & context queue", "#fbbf24"],
                ["Cinelerra-GG", "Video Editor", "Native 5.1 Infinity .deb • 4-Window UI", "#38bdf8"],
                ["Calligra Suite", "Office & Docs", "KDE-native Words, Sheets & Stage", "#2ecfff"],
                ["VLC + Codecs", "Media Playback", "Plays every format out of the box", "#f97316"],
                ["HomeBank & GDebi", "Finance & .deb", "Personal budgets + one-click installs", "#22c55e"],
              ].map(([name, role, desc, dot]) => `
                <div style="background:rgba(10,16,28,0.88);border:1px solid rgba(120,165,225,0.16);border-radius:16px;padding:20px;">
                  <div style="display:flex;align-items:center;gap:12px;margin-bottom:10px;">
                    <div style="width:14px;height:14px;border-radius:50%;background:${dot};box-shadow:0 0 12px ${dot};"></div>
                    <div style="font-size:21px;font-weight:700;color:#f4f8ff;">${name}</div>
                  </div>
                  <div style="font-size:13px;font-weight:700;color:#4de0ff;text-transform:uppercase;letter-spacing:0.06em;margin-bottom:6px;">${role}</div>
                  <div style="font-size:15px;line-height:1.4;color:#99b0d1;">${desc}</div>
                </div>
              `).join("")}
            </div>
          </div>`,
        },
      },
      {
        file: "05-workspace-chrome.png",
        stepNum: 5,
        stepLabel: "WORKSPACE DESIGN",
        title: "Focused",
        accentWord: "Desktop Layout",
        subtitle: "Modern widescreen displays have plenty of width and precious vertical height. Noxis puts your panel on the left and keeps window chrome effortless.",
        bodyHtml: {
          left: `<div class="bullets">
            <div class="bullet"><div class="b-dot"></div><div><strong>56px Vertical Left Panel</strong><p>Launcher, pinned apps, Side Shell toggle, tray, and clock sit cleanly on the left edge — giving apps 100% of vertical screen height.</p></div></div>
            <div class="bullet"><div class="b-dot"></div><div><strong>Left-Aligned Window Controls</strong><p>Minimal Close and Minimize buttons on the left; double-click any titlebar to maximize cleanly without visual clutter.</p></div></div>
            <div class="bullet"><div class="b-dot"></div><div><strong>Breeze Dark &amp; Ubuntu Typography</strong><p>Consistent dark night-sky styling across Qt and GTK apps with crisp Ubuntu and Ubuntu Mono fonts.</p></div></div>
          </div>`,
          right: `<div class="visual-card" style="padding:26px;">
            <div style="background:#070c15;border:1px solid rgba(255,255,255,0.1);border-radius:18px;height:520px;display:flex;overflow:hidden;">
              <!-- Left Panel -->
              <div style="width:58px;background:#0e1626;border-right:1px solid rgba(46,207,255,0.22);display:flex;flex-direction:column;align-items:center;justify-content:space-between;padding:18px 0;">
                <div style="display:flex;flex-direction:column;gap:14px;align-items:center;">
                  ${noxisEmblemSvg(34, 0.4, 5)}
                  <div style="width:30px;height:30px;border-radius:9px;background:rgba(239,68,68,0.25);border:1px solid rgba(239,68,68,0.5);"></div>
                  <div style="width:30px;height:30px;border-radius:9px;background:rgba(46,207,255,0.22);border:1px solid rgba(46,207,255,0.55);"></div>
                  <div style="width:30px;height:30px;border-radius:9px;background:rgba(255,255,255,0.09);"></div>
                  <div style="width:30px;height:30px;border-radius:9px;background:rgba(255,255,255,0.09);"></div>
                </div>
                <div style="display:flex;flex-direction:column;gap:10px;align-items:center;">
                  <div style="width:30px;height:30px;border-radius:9px;background:linear-gradient(135deg,#4de0ff,#1b8ef2);"></div>
                  <div style="font-size:11px;color:#b8cbe6;font-family:${MONO_STACK};">19:40</div>
                </div>
              </div>
              <!-- Window mockup -->
              <div style="flex:1;padding:34px;display:flex;align-items:center;justify-content:center;background:radial-gradient(circle at 60% 30%, rgba(46,207,255,0.14), transparent 60%);">
                <div style="width:100%;height:100%;background:#121b2b;border:1px solid rgba(46,207,255,0.28);border-radius:16px;overflow:hidden;box-shadow:0 24px 60px rgba(0,0,0,0.55);display:flex;flex-direction:column;">
                  <!-- Titlebar with left Close & Minimize only -->
                  <div style="height:44px;background:#0d1421;border-bottom:1px solid rgba(255,255,255,0.07);display:flex;align-items:center;padding:0 16px;gap:10px;">
                    <div style="width:13px;height:13px;border-radius:50%;background:#f87171;"></div>
                    <div style="width:13px;height:13px;border-radius:50%;background:#fbbf24;"></div>
                    <div style="flex:1;text-align:center;font-size:14px;font-weight:600;color:#cbd8ee;margin-right:36px;">Dolphin &mdash; Double-click titlebar to maximize</div>
                  </div>
                  <div style="flex:1;padding:24px;display:grid;grid-template-columns:150px 1fr;gap:18px;">
                    <div style="background:rgba(255,255,255,0.03);border-radius:10px;padding:14px;display:flex;flex-direction:column;gap:10px;font-size:14px;color:#93aacd;">
                      <div style="color:#4de0ff;font-weight:700;">Home</div>
                      <div>Desktop</div>
                      <div>Documents</div>
                      <div>Downloads</div>
                      <div>Projects</div>
                    </div>
                    <div style="display:grid;grid-template-columns:repeat(3,1fr);gap:14px;align-content:start;">
                      ${["Documents","Music","Pictures","Videos","Projects","Downloads"].map(f => `
                        <div style="background:rgba(46,207,255,0.07);border:1px solid rgba(46,207,255,0.18);border-radius:12px;padding:16px;text-align:center;">
                          <div style="width:36px;height:28px;margin:0 auto 10px;border-radius:6px;background:linear-gradient(135deg,#4de0ff,#1b8ef2);opacity:0.85;"></div>
                          <div style="font-size:13px;color:#d6e4fa;">${f}</div>
                        </div>
                      `).join("")}
                    </div>
                  </div>
                </div>
              </div>
            </div>
          </div>`,
        },
      },
      {
        file: "06-apt-freedom.png",
        stepNum: 6,
        stepLabel: "PACKAGING POLICY",
        title: "APT-First,",
        accentWord: "Never Locked Down",
        subtitle: "Noxis ships a lean, native Debian/APT base image — without forcing Snaps on you and without blocking you from adding anything later.",
        bodyHtml: {
          left: `<div class="bullets">
            <div class="bullet"><div class="b-dot"></div><div><strong>Zero Snap Stack on the Base ISO</strong><p>No snapd daemon, no Snap Store, no Snap-wrapped browser, and no Discover Snap backend slowing down boot or updates.</p></div></div>
            <div class="bullet"><div class="b-dot"></div><div><strong>No Artificial APT Blocks</strong><p>Unlike distros that pin or forbid packages, Noxis respects your ownership — install Snap, Flatpak, or AppImage anytime if you want.</p></div></div>
            <div class="bullet"><div class="b-dot"></div><div><strong>Mint-Style Media Codecs Ready</strong><p>Restricted extras and GStreamer codecs come pre-installed so video, audio, and web media work immediately.</p></div></div>
          </div>`,
          right: `<div class="visual-card" style="padding:32px;display:flex;flex-direction:column;gap:20px;">
            <div style="font-size:22px;font-weight:700;color:#f2f7ff;">Base Image Policy</div>
            ${[
              ["APT & Native .deb", "Primary & Default", "#2ecfff", "100%"],
              ["Media Codecs & Drivers", "Pre-installed", "#22c55e", "100%"],
              ["Snapd / Snap Store", "Omitted (Never Blocked)", "#94a3b8", "0%"],
              ["Flatpak / AppImage", "Optional — Install Anytime", "#94a3b8", "0%"],
            ].map(([label, tag, col, pct]) => `
              <div style="background:rgba(10,16,28,0.88);border:1px solid rgba(255,255,255,0.08);border-radius:16px;padding:18px 22px;">
                <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:10px;">
                  <span style="font-size:19px;font-weight:700;color:#eef4ff;">${label}</span>
                  <span style="font-size:14px;font-weight:700;color:${col};">${tag}</span>
                </div>
                <div style="height:8px;background:rgba(255,255,255,0.08);border-radius:999px;overflow:hidden;">
                  <div style="width:${pct};height:100%;background:${col};border-radius:999px;"></div>
                </div>
              </div>
            `).join("")}
          </div>`,
        },
      },
      {
        file: "07-built-on-lts.png",
        stepNum: 7,
        stepLabel: "READY SOON",
        title: "Almost Ready",
        accentWord: "for Takeoff",
        subtitle: "Your Noxis 26.04.1 LTS installation is wrapping up. Reboot into a clean, dark, responsive desktop built for daily work.",
        bodyHtml: {
          left: `<div class="bullets">
            <div class="bullet"><div class="b-dot"></div><div><strong>Long-Term Security Updates</strong><p>Backed by Ubuntu 26.04 LTS repositories for predictable, stable updates across years of daily use.</p></div></div>
            <div class="bullet"><div class="b-dot"></div><div><strong>Pure Plasma 6 Under the Hood</strong><p>No forked compositor or fragile desktop hacks — everything stays compatible with upstream KDE updates.</p></div></div>
            <div class="bullet"><div class="b-dot"></div><div><strong>Start With the Side Panel</strong><p>After your first login, hit <b>Meta+A</b> or touch the bottom-right corner to explore Noxis Control Center.</p></div></div>
          </div>`,
          right: `<div class="visual-card" style="padding:44px;text-align:center;">
            <div style="display:flex;justify-content:center;margin-bottom:24px;">${noxisEmblemSvg(156, 0.55, 4)}</div>
            <div style="font-size:38px;font-weight:800;color:#f7fbff;margin-bottom:12px;">Thank you for choosing Noxis</div>
            <div style="font-size:20px;color:#9eb5d6;line-height:1.5;max-width:560px;margin:0 auto 28px;">
              Clean defaults. Instant side controls. Fast native apps. Welcome to your new workspace.
            </div>
            <div style="display:inline-block;padding:12px 26px;border-radius:999px;background:rgba(46,207,255,0.14);border:1px solid rgba(46,207,255,0.38);font-family:${MONO_STACK};font-size:17px;color:#4de0ff;">
              github.com/dark1ltg/noxis
            </div>
          </div>`,
        },
      },
    ];

    for (const s of slides) {
      await renderPng(cdp, {
        width: 1920,
        height: 1080,
        transparent: false,
        outPath: path.join(CALA_DIR, s.file),
        html: slideShell(s),
      });
      console.log(`  rendered ${s.file}`);
    }

    console.log("All Noxis branding assets rendered successfully.");
  } finally {
    await cdp.close();
  }
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
