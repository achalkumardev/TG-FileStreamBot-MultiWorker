// index.js
var DEFAULT_EDGE_URL = "https://tg-stream-edge.stream-bot.workers.dev";
function renderWakeDownloadPage(currentUrl, edgeUrl) {
  const msgId = currentUrl.pathname.replace(/^\/stream\/(\d+).*$/, "$1");
  const watchUrl = `${edgeUrl}/watch/${msgId}${currentUrl.search}`;
  return `<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
  <title>\u26A1 Turbo Engine Waking Up \u2022 Direct Download</title>
  
  <link rel="preconnect" href="https://fonts.googleapis.com">
  <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
  <link href="https://fonts.googleapis.com/css2?family=Plus+Jakarta+Sans:wght@400;500;600;700;800&family=JetBrains+Mono:wght@500;700&display=swap" rel="stylesheet">
  <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.5.1/css/all.min.css" />

  <style>
    :root {
      --bg-base: #06080d;
      --bg-surface: rgba(15, 20, 32, 0.75);
      --bg-card: rgba(22, 29, 47, 0.65);
      --border-subtle: rgba(255, 255, 255, 0.08);
      --border-focus: rgba(99, 102, 241, 0.45);
      --primary: #6366f1;
      --primary-light: #818cf8;
      --primary-glow: rgba(99, 102, 241, 0.4);
      --accent-cyan: #06b6d4;
      --accent-emerald: #10b981;
      --text-main: #f8fafc;
      --text-muted: #94a3b8;
      --text-dim: #64748b;
      --radius-xl: 24px;
      --radius-lg: 16px;
      --radius-md: 12px;
      --font-sans: 'Plus Jakarta Sans', -apple-system, sans-serif;
      --font-mono: 'JetBrains Mono', monospace;
    }

    * {
      box-sizing: border-box;
      margin: 0;
      padding: 0;
      -webkit-tap-highlight-color: transparent;
    }

    body {
      background-color: var(--bg-base);
      color: var(--text-main);
      font-family: var(--font-sans);
      min-height: 100vh;
      display: flex;
      flex-direction: column;
      align-items: center;
      justify-content: center;
      padding: 24px 16px;
      position: relative;
      overflow-x: hidden;
    }

    /* Ambient Background Lights */
    .ambient-glow-1 {
      position: fixed;
      top: -150px;
      left: 10%;
      width: 550px;
      height: 550px;
      background: radial-gradient(circle, rgba(99, 102, 241, 0.22) 0%, rgba(99, 102, 241, 0) 70%);
      filter: blur(80px);
      pointer-events: none;
      z-index: 0;
    }

    .ambient-glow-2 {
      position: fixed;
      bottom: -150px;
      right: 10%;
      width: 500px;
      height: 500px;
      background: radial-gradient(circle, rgba(6, 182, 212, 0.18) 0%, rgba(6, 182, 212, 0) 70%);
      filter: blur(80px);
      pointer-events: none;
      z-index: 0;
    }

    /* Main Container */
    .wake-card {
      position: relative;
      z-index: 10;
      width: 100%;
      max-width: 520px;
      background: var(--bg-surface);
      backdrop-filter: blur(24px);
      -webkit-backdrop-filter: blur(24px);
      border: 1px solid var(--border-subtle);
      border-radius: var(--radius-xl);
      padding: 36px 32px;
      box-shadow: 0 25px 60px -15px rgba(0, 0, 0, 0.7), 0 0 0 1px rgba(255, 255, 255, 0.04);
      text-align: center;
      display: flex;
      flex-direction: column;
      align-items: center;
    }

    /* Header Badge */
    .wake-badge {
      display: inline-flex;
      align-items: center;
      gap: 8px;
      background: rgba(99, 102, 241, 0.12);
      border: 1px solid rgba(99, 102, 241, 0.3);
      padding: 6px 14px;
      border-radius: 9999px;
      font-size: 12px;
      font-weight: 600;
      color: var(--primary-light);
      margin-bottom: 24px;
      letter-spacing: 0.02em;
    }

    .pulse-dot {
      width: 8px;
      height: 8px;
      background: var(--primary-light);
      border-radius: 50%;
      box-shadow: 0 0 10px var(--primary);
      animation: pulse 1.5s infinite;
    }

    @keyframes pulse {
      0%, 100% { opacity: 1; transform: scale(1); }
      50% { opacity: 0.4; transform: scale(0.85); }
    }

    /* Animated Countdown Wheel */
    .timer-container {
      position: relative;
      width: 140px;
      height: 140px;
      margin: 8px 0 24px;
      display: flex;
      align-items: center;
      justify-content: center;
    }

    .timer-svg {
      width: 100%;
      height: 100%;
      transform: rotate(-90deg);
    }

    .timer-circle-bg {
      fill: none;
      stroke: rgba(255, 255, 255, 0.06);
      stroke-width: 6;
    }

    .timer-circle-progress {
      fill: none;
      stroke: url(#timerGradient);
      stroke-width: 6;
      stroke-linecap: round;
      stroke-dasharray: 377;
      stroke-dashoffset: 0;
      transition: stroke-dashoffset 1s linear;
    }

    .timer-content {
      position: absolute;
      display: flex;
      flex-direction: column;
      align-items: center;
      justify-content: center;
    }

    .timer-number {
      font-family: var(--font-mono);
      font-size: 42px;
      font-weight: 800;
      color: var(--text-main);
      line-height: 1;
      letter-spacing: -0.04em;
    }

    .timer-unit {
      font-size: 11px;
      font-weight: 600;
      color: var(--text-muted);
      text-transform: uppercase;
      letter-spacing: 0.1em;
      margin-top: 4px;
    }

    /* Titles */
    .wake-title {
      font-size: 24px;
      font-weight: 700;
      letter-spacing: -0.03em;
      color: var(--text-main);
      margin-bottom: 8px;
    }

    .wake-desc {
      font-size: 14px;
      color: var(--text-muted);
      line-height: 1.6;
      max-width: 420px;
      margin-bottom: 24px;
    }

    /* Sequence Pills */
    .sequence-box {
      width: 100%;
      background: var(--bg-card);
      border: 1px solid var(--border-subtle);
      border-radius: var(--radius-md);
      padding: 14px 16px;
      margin-bottom: 24px;
      display: flex;
      flex-direction: column;
      gap: 10px;
      text-align: left;
    }

    .step-item {
      display: flex;
      align-items: center;
      gap: 10px;
      font-size: 13px;
      color: var(--text-muted);
    }

    .step-item.active {
      color: var(--text-main);
      font-weight: 600;
    }

    .step-item.done {
      color: var(--accent-emerald);
    }

    .step-icon {
      width: 18px;
      height: 18px;
      display: flex;
      align-items: center;
      justify-content: center;
      font-size: 12px;
    }

    /* Action Buttons */
    .btn-group {
      width: 100%;
      display: flex;
      flex-direction: column;
      gap: 12px;
    }

    .btn {
      width: 100%;
      padding: 13px 20px;
      border-radius: var(--radius-md);
      font-size: 14px;
      font-weight: 600;
      font-family: var(--font-sans);
      cursor: pointer;
      display: inline-flex;
      align-items: center;
      justify-content: center;
      gap: 8px;
      text-decoration: none;
      transition: all 0.2s ease;
      border: none;
    }

    .btn-primary {
      background: linear-gradient(135deg, var(--primary) 0%, #4f46e5 100%);
      color: #ffffff;
      box-shadow: 0 8px 24px -6px var(--primary-glow);
    }

    .btn-primary:hover {
      transform: translateY(-2px);
      box-shadow: 0 12px 28px -4px var(--primary-glow);
    }

    .btn-secondary {
      background: rgba(255, 255, 255, 0.05);
      border: 1px solid var(--border-subtle);
      color: var(--text-main);
    }

    .btn-secondary:hover {
      background: rgba(255, 255, 255, 0.09);
      border-color: rgba(255, 255, 255, 0.15);
    }

    .footer-note {
      margin-top: 20px;
      font-size: 12px;
      color: var(--text-dim);
    }
  </style>
</head>
<body>
  <div class="ambient-glow-1"></div>
  <div class="ambient-glow-2"></div>

  <main class="wake-card">
    <div class="wake-badge">
      <span class="pulse-dot"></span>
      <span>VPS Auto-Wake Activated</span>
    </div>

    <div class="timer-container">
      <svg class="timer-svg" viewBox="0 0 140 140">
        <defs>
          <linearGradient id="timerGradient" x1="0%" y1="0%" x2="100%" y2="100%">
            <stop offset="0%" stop-color="#818cf8" />
            <stop offset="100%" stop-color="#06b6d4" />
          </linearGradient>
        </defs>
        <circle class="timer-circle-bg" cx="70" cy="70" r="60" />
        <circle class="timer-circle-progress" id="progressCircle" cx="70" cy="70" r="60" />
      </svg>
      <div class="timer-content">
        <div class="timer-number" id="countdownSec">15</div>
        <div class="timer-unit">Seconds</div>
      </div>
    </div>

    <h1 class="wake-title" id="statusTitle">Starting Turbo Engine...</h1>
    <p class="wake-desc" id="statusDesc">
      The backend stream server is in power-save mode. We are spinning up the 11 MTProto workers. Your download will start automatically!
    </p>

    <div class="sequence-box">
      <div class="step-item done" id="step1">
        <span class="step-icon"><i class="fa-solid fa-check"></i></span>
        <span>AWS EC2 Instance Boot Dispatched</span>
      </div>
      <div class="step-item active" id="step2">
        <span class="step-icon"><i class="fa-solid fa-spinner fa-spin"></i></span>
        <span id="step2Text">Initializing Gotd Workers & Buffer Cache...</span>
      </div>
      <div class="step-item" id="step3">
        <span class="step-icon"><i class="fa-regular fa-circle"></i></span>
        <span>Activating Unthrottled 65+ MB/s Stream Pipe</span>
      </div>
    </div>

    <div class="btn-group">
      <button class="btn btn-primary" id="retryBtn" onclick="handleManualRetry()">
        <i class="fa-solid fa-bolt"></i>
        <span>Download Now</span>
      </button>
      <a class="btn btn-secondary" href="${watchUrl}">
        <i class="fa-solid fa-play"></i>
        <span>Watch in Web Player Instead</span>
      </a>
    </div>

    <div class="footer-note">
      Powered by Cloudflare Anycast Edge & Gotd Multi-Worker MTProto Pool
    </div>
  </main>

  <script>
    const TOTAL_SECONDS = 15;
    let secondsLeft = TOTAL_SECONDS;
    const circumference = 2 * Math.PI * 60; // ~377

    const secElem = document.getElementById('countdownSec');
    const circleElem = document.getElementById('progressCircle');
    const titleElem = document.getElementById('statusTitle');
    const descElem = document.getElementById('statusDesc');
    const step2Elem = document.getElementById('step2');
    const step3Elem = document.getElementById('step3');
    const retryBtn = document.getElementById('retryBtn');

    // Trigger Edge Wake endpoint in background
    fetch('${edgeUrl}/api/wake', { method: 'POST' }).catch(() => {});

    // Countdown Timer Loop
    const timerInterval = setInterval(() => {
      secondsLeft--;
      if (secondsLeft < 0) secondsLeft = 0;

      secElem.innerText = secondsLeft;
      const offset = circumference - (secondsLeft / TOTAL_SECONDS) * circumference;
      circleElem.style.strokeDashoffset = offset;

      if (secondsLeft <= 8) {
        step2Elem.className = 'step-item done';
        step2Elem.querySelector('.step-icon').innerHTML = '<i class="fa-solid fa-check"></i>';
        step3Elem.className = 'step-item active';
        step3Elem.querySelector('.step-icon').innerHTML = '<i class="fa-solid fa-spinner fa-spin"></i>';
      }

      // Check if engine is ready
      if (secondsLeft <= 10) {
        probeAndDownload();
      }

      if (secondsLeft === 0) {
        clearInterval(timerInterval);
        titleElem.innerText = 'Connecting to Stream...';
        descElem.innerText = 'Finishing worker handshake. Downloading file...';
        setTimeout(() => {
          window.location.reload();
        }, 1200);
      }
    }, 1000);

    let isTriggering = false;
    async function probeAndDownload() {
      if (isTriggering) return;
      try {
        const resp = await fetch(window.location.href, { method: 'HEAD' });
        if (resp.status === 200 || resp.status === 206) {
          isTriggering = true;
          clearInterval(timerInterval);
          secElem.innerText = '0';
          circleElem.style.strokeDashoffset = circumference;
          titleElem.innerText = 'Engine Online! \u{1F680}';
          descElem.innerText = 'Stream pipe established. Starting high-speed download...';
          step3Elem.className = 'step-item done';
          step3Elem.querySelector('.step-icon').innerHTML = '<i class="fa-solid fa-check"></i>';
          setTimeout(() => {
            window.location.reload();
          }, 800);
        }
      } catch {}
    }

    function handleManualRetry() {
      retryBtn.innerHTML = '<i class="fa-solid fa-spinner fa-spin"></i> Connecting...';
      window.location.reload();
    }
  <\/script>
</body>
</html>`;
}
export default {
  async fetch(request, env, ctx) {
    const url = new URL(request.url);
    const edgeUrl = env.EDGE_URL || DEFAULT_EDGE_URL;
    if (url.pathname.startsWith("/watch/") || url.pathname.startsWith("/open/")) {
      const targetEdgePlayer = new URL(url.pathname + url.search, edgeUrl);
      return Response.redirect(targetEdgePlayer.toString(), 307);
    }
    const origin = env.ORIGIN_URL || "https://hispanic-jesus-thinking-long.trycloudflare.com";
    const normalizedPathname = url.pathname.replace(/^(\/stream\/\d+)\/.*$/, "$1");
    const targetUrl = new URL(normalizedPathname + url.search, origin);
    const headers = new Headers(request.headers);
    headers.set("Host", new URL(origin).host);
    const forwardReq = new Request(targetUrl.toString(), {
      method: request.method,
      headers,
      body: request.method !== "GET" && request.method !== "HEAD" ? request.body : void 0,
      redirect: "manual"
    });
    try {
      const response = await fetch(forwardReq);
      if (response.status >= 500) {
        throw new Error(`Origin returned HTTP ${response.status}`);
      }
      const responseHeaders = new Headers(response.headers);
      responseHeaders.set("Access-Control-Allow-Origin", "*");
      responseHeaders.set("Access-Control-Allow-Methods", "GET, HEAD, POST, OPTIONS");
      responseHeaders.set("Access-Control-Allow-Headers", "*");
      return new Response(response.body, {
        status: response.status,
        statusText: response.statusText,
        headers: responseHeaders
      });
    } catch (err) {
      if (ctx && ctx.waitUntil) {
        ctx.waitUntil(
          fetch(`${edgeUrl}/api/wake`, { method: "POST" }).catch(() => {
          })
        );
      }
      if (url.pathname.startsWith("/stream/")) {
        const html = renderWakeDownloadPage(url, edgeUrl);
        return new Response(html, {
          status: 200,
          headers: {
            "Content-Type": "text/html; charset=utf-8",
            "Cache-Control": "no-store, no-cache, must-revalidate"
          }
        });
      }
      return new Response(
        JSON.stringify({
          ok: false,
          status: "sleeping",
          message: "Turbo Streaming Engine is in power-save mode. Wake signal dispatched.",
          timestamp: Date.now()
        }),
        {
          status: 503,
          headers: {
            "Content-Type": "application/json",
            "Retry-After": "15"
          }
        }
      );
    }
  }
};
