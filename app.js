const els = {
  balance: document.querySelector("#balance"),
  betAmount: document.querySelector("#betAmount"),
  autoCashout: document.querySelector("#autoCashout"),
  primaryAction: document.querySelector("#primaryAction"),
  resetBank: document.querySelector("#resetBank"),
  chart: document.querySelector("#chart"),
  status: document.querySelector("#status"),
  multiplier: document.querySelector("#multiplier"),
  history: document.querySelector("#history"),
  roundNumber: document.querySelector("#roundNumber"),
  lastResult: document.querySelector("#lastResult"),
  potentialWin: document.querySelector("#potentialWin"),
  clientSeed: document.querySelector("#clientSeed"),
  serverHash: document.querySelector("#serverHash"),
  nonce: document.querySelector("#nonce"),
  roundHash: document.querySelector("#roundHash"),
  newSeed: document.querySelector("#newSeed"),
};

const ctx = els.chart.getContext("2d");
const encoder = new TextEncoder();

const state = {
  balance: 1000,
  nonce: 0,
  serverSeed: "",
  serverHash: "",
  roundHash: "",
  crashAt: 1,
  multiplier: 1,
  running: false,
  bet: null,
  startTime: 0,
  raf: 0,
  history: [],
};

function dollars(value) {
  return value.toLocaleString("en-US", { style: "currency", currency: "USD" });
}

function hex(buffer) {
  return [...new Uint8Array(buffer)].map((byte) => byte.toString(16).padStart(2, "0")).join("");
}

async function sha256(message) {
  const bytes = encoder.encode(message);
  const browserCrypto = globalThis.crypto;
  if (browserCrypto?.subtle) {
    return hex(await browserCrypto.subtle.digest("SHA-256", bytes));
  }
  return sha256Fallback(bytes);
}

function sha256Fallback(bytes) {
  const rightRotate = (value, amount) => (value >>> amount) | (value << (32 - amount));
  const constants = [
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
    0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
    0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
    0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
    0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
    0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
  ];
  const hash = [0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19];
  const bitLength = bytes.length * 8;
  const paddedLength = (((bytes.length + 9 + 63) >> 6) << 6);
  const padded = new Uint8Array(paddedLength);
  padded.set(bytes);
  padded[bytes.length] = 0x80;
  new DataView(padded.buffer).setUint32(paddedLength - 4, bitLength);

  for (let offset = 0; offset < padded.length; offset += 64) {
    const words = new Uint32Array(64);
    const view = new DataView(padded.buffer, offset, 64);
    for (let i = 0; i < 16; i += 1) words[i] = view.getUint32(i * 4);
    for (let i = 16; i < 64; i += 1) {
      const s0 = rightRotate(words[i - 15], 7) ^ rightRotate(words[i - 15], 18) ^ (words[i - 15] >>> 3);
      const s1 = rightRotate(words[i - 2], 17) ^ rightRotate(words[i - 2], 19) ^ (words[i - 2] >>> 10);
      words[i] = (words[i - 16] + s0 + words[i - 7] + s1) >>> 0;
    }

    let [a, b, c, d, e, f, g, h] = hash;
    for (let i = 0; i < 64; i += 1) {
      const s1 = rightRotate(e, 6) ^ rightRotate(e, 11) ^ rightRotate(e, 25);
      const ch = (e & f) ^ (~e & g);
      const temp1 = (h + s1 + ch + constants[i] + words[i]) >>> 0;
      const s0 = rightRotate(a, 2) ^ rightRotate(a, 13) ^ rightRotate(a, 22);
      const maj = (a & b) ^ (a & c) ^ (b & c);
      const temp2 = (s0 + maj) >>> 0;
      h = g;
      g = f;
      f = e;
      e = (d + temp1) >>> 0;
      d = c;
      c = b;
      b = a;
      a = (temp1 + temp2) >>> 0;
    }

    hash[0] = (hash[0] + a) >>> 0;
    hash[1] = (hash[1] + b) >>> 0;
    hash[2] = (hash[2] + c) >>> 0;
    hash[3] = (hash[3] + d) >>> 0;
    hash[4] = (hash[4] + e) >>> 0;
    hash[5] = (hash[5] + f) >>> 0;
    hash[6] = (hash[6] + g) >>> 0;
    hash[7] = (hash[7] + h) >>> 0;
  }

  return hash.map((value) => value.toString(16).padStart(8, "0")).join("");
}

function randomSeed() {
  const bytes = new Uint8Array(24);
  const browserCrypto = globalThis.crypto;
  if (browserCrypto?.getRandomValues) {
    browserCrypto.getRandomValues(bytes);
  } else {
    for (let i = 0; i < bytes.length; i += 1) bytes[i] = Math.floor(Math.random() * 256);
  }
  return [...bytes].map((byte) => byte.toString(16).padStart(2, "0")).join("");
}

function crashFromHash(hash) {
  const slice = hash.slice(0, 13);
  const number = parseInt(slice, 16);
  const max = 0x1fffffffffffff;
  if (number % 33 === 0) return 1;
  const raw = (100 * max - number) / (max - number);
  return Math.max(1, Math.floor(raw) / 100);
}

async function rotateSeed() {
  state.serverSeed = randomSeed();
  state.serverHash = await sha256(state.serverSeed);
  state.nonce = 0;
  state.history = [];
  updateHud();
  drawIdle();
}

async function prepareRound() {
  const clientSeed = els.clientSeed.value.trim() || "default-client";
  state.roundHash = await sha256(`${state.serverSeed}:${clientSeed}:${state.nonce}`);
  state.crashAt = crashFromHash(state.roundHash);
  state.nonce += 1;
}

function readBet() {
  const amount = Math.max(1, Number(els.betAmount.value) || 1);
  const autoAt = Math.max(1.01, Number(els.autoCashout.value) || 2);
  els.betAmount.value = amount.toFixed(0);
  els.autoCashout.value = autoAt.toFixed(2);
  return { amount, autoAt };
}

async function placeBet() {
  if (state.running) {
    cashOut(false);
    return;
  }

  const next = readBet();
  if (next.amount > state.balance) {
    els.status.textContent = "Not enough balance";
    return;
  }

  await prepareRound();
  state.balance -= next.amount;
  state.bet = { ...next, cashed: false };
  state.multiplier = 1;
  state.running = true;
  state.startTime = performance.now();
  document.body.classList.remove("crashed", "won");
  els.status.textContent = "Flying";
  els.primaryAction.classList.add("cashout");
  updateHud();
  loop();
}

function cashOut(auto) {
  if (!state.running || !state.bet || state.bet.cashed) return;
  state.bet.cashed = true;
  const win = state.bet.amount * state.multiplier;
  state.balance += win;
  els.status.textContent = auto ? "Auto cashed out" : "Cashed out";
  document.body.classList.add("won");
  updateHud();
}

function finishRound() {
  state.running = false;
  cancelAnimationFrame(state.raf);
  const crashed = state.crashAt.toFixed(2);
  state.history.unshift(state.crashAt);
  state.history = state.history.slice(0, 12);
  els.status.textContent = state.bet?.cashed ? "Round ended" : "Crashed";
  els.lastResult.textContent = `${crashed}x`;
  document.body.classList.add("crashed");
  els.primaryAction.classList.remove("cashout");
  state.bet = null;
  updateHud();
  drawChart(true);
}

function loop(now = performance.now()) {
  const seconds = (now - state.startTime) / 1000;
  state.multiplier = Math.max(1, Math.pow(1.18, seconds * 3.35));

  if (state.bet && !state.bet.cashed && state.multiplier >= state.bet.autoAt) {
    cashOut(true);
  }

  if (state.multiplier >= state.crashAt) {
    state.multiplier = state.crashAt;
    finishRound();
    return;
  }

  updateHud();
  drawChart(false);
  state.raf = requestAnimationFrame(loop);
}

function updateHud() {
  const currentBet = Number(els.betAmount.value) || 0;
  const shownMultiplier = state.running ? state.multiplier : Math.max(1, state.multiplier);
  els.balance.textContent = dollars(state.balance);
  els.primaryAction.textContent = state.running ? `Cash Out ${dollars((state.bet?.amount || 0) * shownMultiplier)}` : `Bet ${dollars(currentBet)}`;
  els.multiplier.textContent = `${shownMultiplier.toFixed(2)}x`;
  els.roundNumber.textContent = String(state.nonce);
  els.potentialWin.textContent = state.running && state.bet ? dollars(state.bet.amount * shownMultiplier) : dollars(currentBet * (Number(els.autoCashout.value) || 0));
  els.serverHash.textContent = state.serverHash || "--";
  els.nonce.textContent = String(state.nonce);
  els.roundHash.textContent = state.roundHash || "--";
  els.history.innerHTML = state.history.map((value) => {
    const tone = value >= 5 ? "hot" : value >= 2 ? "good" : "";
    return `<span class="chip ${tone}">${value.toFixed(2)}x</span>`;
  }).join("");
}

function fitCanvas() {
  const rect = els.chart.getBoundingClientRect();
  const ratio = window.devicePixelRatio || 1;
  els.chart.width = Math.max(320, Math.floor(rect.width * ratio));
  els.chart.height = Math.max(300, Math.floor(rect.height * ratio));
  ctx.setTransform(ratio, 0, 0, ratio, 0, 0);
}

function drawGrid(width, height) {
  ctx.clearRect(0, 0, width, height);
  ctx.fillStyle = "#111820";
  ctx.fillRect(0, 0, width, height);
  ctx.strokeStyle = "rgba(255,255,255,0.08)";
  ctx.lineWidth = 1;

  for (let x = 44; x < width; x += 72) {
    ctx.beginPath();
    ctx.moveTo(x, 20);
    ctx.lineTo(x, height - 46);
    ctx.stroke();
  }

  for (let y = 44; y < height - 46; y += 58) {
    ctx.beginPath();
    ctx.moveTo(34, y);
    ctx.lineTo(width - 24, y);
    ctx.stroke();
  }
}

function drawChart(crashed) {
  const width = els.chart.clientWidth;
  const height = els.chart.clientHeight;
  drawGrid(width, height);

  const padX = 44;
  const padBottom = 62;
  const maxX = width - padX - 34;
  const maxY = height - padBottom - 30;
  const progress = Math.min(1, Math.log(state.multiplier) / Math.log(Math.max(2.2, state.crashAt + 1.2)));
  const endX = padX + maxX * Math.max(0.06, progress);
  const endY = height - padBottom - maxY * Math.min(0.88, Math.log(state.multiplier) / Math.log(14));

  const gradient = ctx.createLinearGradient(padX, endY, endX, height - padBottom);
  gradient.addColorStop(0, crashed ? "#ff5f68" : "#4bc5e8");
  gradient.addColorStop(1, crashed ? "#f5c35b" : "#49d68c");

  ctx.beginPath();
  ctx.moveTo(padX, height - padBottom);
  ctx.quadraticCurveTo(width * 0.38, height - padBottom - maxY * 0.08, endX, endY);
  ctx.strokeStyle = gradient;
  ctx.lineWidth = 6;
  ctx.lineCap = "round";
  ctx.stroke();

  ctx.beginPath();
  ctx.arc(endX, endY, 9, 0, Math.PI * 2);
  ctx.fillStyle = crashed ? "#ff5f68" : "#f5c35b";
  ctx.fill();

  ctx.fillStyle = "rgba(245, 247, 248, 0.6)";
  ctx.font = "700 12px Inter, system-ui, sans-serif";
  ctx.fillText("1.00x", padX - 4, height - 32);
  ctx.fillText(`${Math.max(2, state.multiplier).toFixed(1)}x`, width - 78, 34);
}

function drawIdle() {
  fitCanvas();
  state.multiplier = 1;
  drawChart(false);
}

els.primaryAction.addEventListener("click", placeBet);
els.resetBank.addEventListener("click", () => {
  state.balance = 1000;
  state.bet = null;
  state.running = false;
  cancelAnimationFrame(state.raf);
  document.body.classList.remove("crashed", "won");
  els.status.textContent = "Place your bet";
  updateHud();
  drawIdle();
});
els.newSeed.addEventListener("click", rotateSeed);
els.betAmount.addEventListener("input", updateHud);
els.autoCashout.addEventListener("input", updateHud);
window.addEventListener("resize", () => {
  fitCanvas();
  drawChart(document.body.classList.contains("crashed"));
});

rotateSeed();
