const http = require("http");
const { WebSocketServer } = require("ws");

const PORT = Number(process.env.PORT || 8080);
const STALE_MS = 15000;
const TICK_MS = 65;

const pilots = new Map();
let nextId = 1;

const server = http.createServer((req, res) => {
  if (req.url === "/" || req.url === "/health") {
    res.writeHead(200, { "Content-Type": "application/json" });
    res.end(JSON.stringify({ status: "ok", pilots: pilots.size }));
    return;
  }
  res.writeHead(404);
  res.end("Not found");
});

const wss = new WebSocketServer({ server });

wss.on("connection", (ws) => {
  const id = "p" + nextId++;
  ws.pilotId = id;
  ws.send(JSON.stringify({ type: "welcome", id }));

  ws.on("message", (raw) => {
    let msg;
    try {
      msg = JSON.parse(raw.toString());
    } catch {
      return;
    }
    if (!msg) return;
    if (msg.type === "chat") {
      const chatPkt = JSON.stringify({
        type: "chat",
        captain: String(msg.captain || "Kaptan").slice(0, 24),
        text: String(msg.text || "").trim().slice(0, 120)
      });
      if (!msg.text || !String(msg.text).trim()) return;
      for (const client of wss.clients) {
        if (client.readyState === 1) client.send(chatPkt);
      }
      return;
    }
    if (msg.type !== "state") return;
    pilots.set(id, {
      id,
      captain: String(msg.captain || "Kaptan").slice(0, 24),
      plane: Number(msg.plane) || 0,
      paint: Number(msg.paint) || 0,
      lon: Number(msg.lon) || 0,
      lat: Number(msg.lat) || 0,
      alt: Number(msg.alt) || 0,
      heading: Number(msg.heading) || 0,
      pitch: Number(msg.pitch) || 0,
      bank: Number(msg.bank) || 0,
      gear: Number(msg.gear) || 0,
      speed: Number(msg.speed) || 0,
      ts: Date.now()
    });
  });

  ws.on("close", () => {
    pilots.delete(id);
  });

  ws.on("error", () => {
    pilots.delete(id);
  });
});

setInterval(() => {
  const now = Date.now();
  for (const [id, p] of pilots.entries()) {
    if (now - p.ts > STALE_MS) pilots.delete(id);
  }
  if (wss.clients.size === 0) return;
  const payload = JSON.stringify({
    type: "world",
    pilots: Array.from(pilots.values())
  });
  for (const client of wss.clients) {
    if (client.readyState === 1) {
      client.send(payload);
    }
  }
}, TICK_MS);

server.listen(PORT, () => {
  console.log(`Horizon Multiplayer listening on port ${PORT}`);
});
