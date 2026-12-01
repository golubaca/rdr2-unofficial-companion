#!/usr/bin/env node
// Mock RDR2 companion plugin: the same WebSocket protocol as plugin/src, with
// a rider looping around Valentine. Useful for working on the app without the
// game (and for screenshots).
//
//   node tools/mock_server.mjs            (add --online to test the Red Dead Online paused notice)
//
// The iOS Simulator can connect to 127.0.0.1; a phone on the LAN uses this
// Mac's IPv4 address. Port 8765, no dependencies.

import crypto from "node:crypto";
import fs from "node:fs";
import http from "node:http";
import path from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const WEB = path.join(ROOT, "web");
const PORT = Number(process.env.PORT || 8765);
const TICK_MS = 200;

function loadConst(file, name) {
  const source = fs.readFileSync(path.join(WEB, file), "utf8");
  const match = source.match(new RegExp(`const ${name} = ([\\s\\S]*?);\\s*$`));
  if (!match) throw new Error(`could not read ${name} from ${file}`);
  return Function(`"use strict"; return (${match[1]});`)();
}

const COMPENDIUM = loadConst("compendium.js", "COMPENDIUM");
const PED_MODELS = loadConst("models.js", "PED_MODELS");

// ---------------------------------------------------------------------------
// Deterministic sample world

let started = Date.now();
const BASE_TIME = { hour: 18, minute: 42, day: 12, month: 5, year: 1899, weekday: 4 };
const COMP_BASES = new Set(["KILLED", "SKINNED", "TRACKED", "CAUGHT", "PICK"]);

function fnv(text) {
  let hash = 2166136261;
  for (let i = 0; i < text.length; i++) {
    hash ^= text.charCodeAt(i);
    hash = Math.imul(hash, 16777619);
  }
  return hash >>> 0;
}

const FIXED_STATS = {
  KILLS: 421,
  HEADSHOTS: 168,
  WEAPON_ACCURACY: 64,
  FURTHEST_KILL: 342,
  EXECUTIONS: 19,
  DISARMS: 7,
  "DIST|WALKING": 231400,
  "DIST|RUNNING": 96400,
  "DIST|SPRINTING": 41200,
  "DIST|MOUNT": 941300,
  "DIST|WAGON": 5100,
  "DIST|COACH": 12400,
  "DIST_TYPE|TRAIN": 8700,
  "DIST|SWIMMING": 1650,
  HONOR_CURRENT: 42,
  LIFETIME_MONEY_EARNED: 5234567,
  LIFETIME_MONEY_SPENT: 3187654,
  HIGHEST_BOUNTY: 50000,
  MISSIONS_PROGRESSED: 52,
  FISH_CAUGHT: 23,
  LEGENDARY_FISH_CAUGHT: 3,
  HORSES_BROKEN: 9,
  DEATHS: 14,
  BATHS_TAKEN: 11,
  SPECIAL_ABILITY_ACTIVE_NUM: 88,
  TOTAL_PLAYING_TIME: (47 * 3600 + 18 * 60) * 1000,
};

function compValue(entryId, base) {
  const entrySeed = fnv(entryId);
  const seed = fnv(entryId + "|" + base);
  // Roughly half of the compendium is logged, so the codex has texture.
  const logged = entrySeed % 100 < 56;
  if (!logged) return 0;
  if (base === "TRACKED" && seed % 11 === 0) return null;
  if (seed % 7 === 0) return 0;
  return 1 + (seed % 8);
}

function statValue(base, perm) {
  const key = perm ? `${base}|${perm}` : base;
  if (Object.hasOwn(FIXED_STATS, key)) return FIXED_STATS[key];
  if (COMP_BASES.has(base) && perm) return compValue(perm, base);
  return null;
}

const HORSES = [];
const ANIMALS = [];
const FISH = [];
for (const [hash, [kind, name]] of Object.entries(PED_MODELS)) {
  const entry = { hash: Number(hash), kind, name };
  if (kind === "horse") HORSES.push(entry);
  else if (kind === "fish") FISH.push(entry);
  else ANIMALS.push(entry);
}

function find(list, name) {
  return list.find((entry) => entry.name.toLowerCase() === name.toLowerCase()) || list[0];
}

const HORSE = find(HORSES, "American Paint") || HORSES[0];
const DEER = find(ANIMALS, "Deer");
const RABBIT = find(ANIMALS, "Rabbit");
const WOLF = find(ANIMALS, "Wolf");
const FOX = find(ANIMALS, "Fox");
const DUCK = find(ANIMALS, "Duck");
const FISH_MODEL = FISH[0];

function playerAt(now) {
  const t = (now - started) / 1000;
  const angle = t * 0.035;
  const radius = 260;
  const x = -368 + Math.cos(angle) * radius;
  const y = 789 + Math.sin(angle) * radius * 0.85;
  const z = 103 + Math.sin(angle * 3) * 4;
  // RAGE heading: 0 = north, counter-clockwise.
  const heading = ((angle * 180) / Math.PI + 92 + 360) % 360;
  return { x, y, z, heading, angle };
}

function clockAt(now) {
  const minutes = Math.floor((now - started) / 4000);
  const total = BASE_TIME.hour * 60 + BASE_TIME.minute + minutes;
  return {
    hour: Math.floor(total / 60) % 24,
    minute: total % 60,
    weekday: BASE_TIME.weekday,
    day: BASE_TIME.day,
    month: BASE_TIME.month,
    year: BASE_TIME.year,
  };
}

function nearbyAt(player) {
  const specs = [
    [HORSE, 18, 12, 2, false],
    [DEER, 42, -26, 2, false],
    [DEER, 58, -5, 1, false],
    [RABBIT, 95, 34, 0, true],
    [WOLF, 128, -72, 2, false],
    [FOX, 61, 52, 1, false],
    [DUCK, -48, -34, 0, false],
    [FISH_MODEL, 86, -96, -1, false],
  ];
  const peds = specs.map(([model, dx, dy, quality, dead], index) => {
    const offset = index * 0.7;
    return [
      model.hash,
      Math.round((player.x + dx + Math.sin(player.angle + offset) * 5) * 10) / 10,
      Math.round((player.y + dy + Math.cos(player.angle + offset) * 5) * 10) / 10,
      dead,
      quality,
    ];
  });
  const objects = [
    ["s_pickup_goldbar01x", Math.round((player.x - 120) * 10) / 10, Math.round((player.y + 60) * 10) / 10],
    ["p_moneybag01x", Math.round((player.x + 74) * 10) / 10, Math.round((player.y - 112) * 10) / 10],
    ["p_coinstack01", Math.round((player.x + 12) * 10) / 10, Math.round((player.y + 148) * 10) / 10],
    // Plants arrive as several objects per plant, as in game; the apps merge them into one marker.
    ["s_inv_parasol01bx", Math.round((player.x - 30) * 10) / 10, Math.round((player.y - 22) * 10) / 10],
    ["s_inv_parasol01bx", Math.round((player.x - 30) * 10) / 10, Math.round((player.y - 22) * 10) / 10],
    ["s_inv_raspberry01bx", Math.round((player.x + 36) * 10) / 10, Math.round((player.y + 20) * 10) / 10],
    ["s_inv_raspberry01bx", Math.round((player.x + 37) * 10) / 10, Math.round((player.y + 21) * 10) / 10],
  ];
  return { peds, objects };
}

const CHALLENGES = {
  bandit: { rank: 6, max: 10 },
  explorer: { rank: 4, max: 10 },
  gambler: { rank: 8, max: 10 },
  herbalist: { rank: 3, max: 10 },
  horseman: { rank: 10, max: 10 },
  masterHunter: { rank: 7, max: 10 },
  sharpshooter: { rank: 5, max: 10 },
  survivalist: { rank: 2, max: 10 },
  weaponsExpert: { rank: 9, max: 10 },
};

const COMPENDIUM_COUNTS = { animals: 91, fish: 11, herbs: 24, horses: 8, gangs: 3 };

function pedStats(position) {
  return {
    x: round(position.x),
    y: round(position.y),
    z: round(position.z),
    heading: round(position.heading),
    health: 132,
    healthMax: 150,
    stamina: 86,
    staminaMax: 100,
    healthCore: 84,
    staminaCore: 73,
    dead: false,
  };
}

function round(value) {
  return Math.round(value * 10) / 10;
}

let companionWaypoint = null;

function makeState(client, now) {
  const player = playerAt(now);
  const clock = clockAt(now);
  const horse = {
    ...pedStats({ ...player, heading: player.heading - 4 }),
    riding: true,
  };
  const stats = {};
  for (const [base, perm] of client.stats) {
    stats[perm ? `${base}|${perm}` : base] = statValue(base, perm);
  }
  const blend = (Math.sin((now - started) / 9000) + 1) / 2;
  return {
    type: "state",
    version: VERSION,
    protocol: 1,
    player: {
      ...pedStats(player),
      deadEye: 45,
      deadEyeMax: 100,
      deadEyeCore: 61,
      bounty: 0,
      wantedLevel: 0,
    },
    horse,
    cash: 123456,
    time: clock,
    weather: { current: "SUNNY", next: "CLOUDS", blend: Math.round(blend * 100) / 100 },
    onMission: false,
    waypoint: { x: -300, y: 995 },
    challenges: CHALLENGES,
    stats,
    compendium: COMPENDIUM_COUNTS,
    nearby: nearbyAt(player),
  };
}

// ---------------------------------------------------------------------------
// Minimal RFC 6455 server (text frames, ping/pong, close)

const clients = new Set();
let clientId = 0;

const server = http.createServer((request, response) => {
  response.writeHead(426, { "Content-Type": "text/plain" });
  response.end("RDR2 companion mock: connect over WebSocket on this port.\n");
});

server.on("upgrade", (request, socket) => {
  const key = request.headers["sec-websocket-key"];
  if (!key) {
    console.log("[mock] upgrade without Sec-WebSocket-Key");
    socket.destroy();
    return;
  }
  const accept = crypto
    .createHash("sha1")
    .update(key + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11")
    .digest("base64");
  socket.write(
    "HTTP/1.1 101 Switching Protocols\r\n" +
      "Upgrade: websocket\r\n" +
      "Connection: Upgrade\r\n" +
      `Sec-WebSocket-Accept: ${accept}\r\n\r\n`
  );
  socket.setNoDelay(true);

  const client = {
    id: ++clientId,
    socket,
    buffer: Buffer.alloc(0),
    stats: [],
    objects: [],
    closed: false,
  };
  clients.add(client);
  console.log(
    `[mock] client ${client.id} WebSocket open (${clients.size} total) ` +
      `from ${request.socket.remoteAddress} ua=${request.headers["user-agent"] || "?"}`
  );

  const close = () => {
    if (client.closed) return;
    client.closed = true;
    clients.delete(client);
    console.log(`[mock] client ${client.id} disconnected (${clients.size} total)`);
  };
  socket.on("close", (code, reason) => {
    console.log(`[mock] client ${client.id} close code=${code} reason=${reason?.toString() || ""}`);
    close();
  });
  socket.on("error", (error) => {
    console.log(`[mock] client ${client.id} socket error: ${error.message}`);
    close();
  });
  socket.on("end", close);
  socket.on("data", (chunk) => {
    client.buffer = Buffer.concat([client.buffer, chunk]);
    readFrames(client);
  });
});

function readFrames(client) {
  while (client.buffer.length >= 2) {
    const first = client.buffer[0];
    const second = client.buffer[1];
    const fin = (first & 0x80) !== 0;
    const opcode = first & 0x0f;
    const masked = (second & 0x80) !== 0;
    let length = second & 0x7f;
    let offset = 2;
    if (length === 126) {
      if (client.buffer.length < 4) return;
      length = client.buffer.readUInt16BE(2);
      offset = 4;
    } else if (length === 127) {
      if (client.buffer.length < 10) return;
      const high = client.buffer.readUInt32BE(2);
      const low = client.buffer.readUInt32BE(6);
      length = high * 2 ** 32 + low;
      offset = 10;
    }
    if (!masked) {
      // Clients must mask; treat an unmasked client as a protocol error.
      client.socket.destroy();
      return;
    }
    if (client.buffer.length < offset + 4 + length) return;
    const mask = client.buffer.subarray(offset, offset + 4);
    offset += 4;
    const payload = Buffer.alloc(length);
    for (let i = 0; i < length; i++) {
      payload[i] = client.buffer[offset + i] ^ mask[i % 4];
    }
    client.buffer = client.buffer.subarray(offset + length);
    if (!fin) continue; // this mock only needs single-frame client messages

    if (opcode === 0x1) {
      handleText(client, payload.toString("utf8"));
    } else if (opcode === 0x8) {
      client.socket.end();
      client.closed = true;
      clients.delete(client);
      return;
    } else if (opcode === 0x9) {
      sendFrame(client, 0xa, payload);
    }
  }
}

function handleText(client, text) {
  if (text.length > 4096) {
    client.socket.destroy();
    return;
  }
  let command;
  try {
    command = JSON.parse(text);
  } catch {
    return;
  }
  if (command.cmd === "watchStats" && Array.isArray(command.stats)) {
    client.stats = command.stats
      .filter((pair) => Array.isArray(pair) && typeof pair[0] === "string")
      .slice(0, 128)
      .map((pair) => [pair[0], typeof pair[1] === "string" ? pair[1] : ""]);
  } else if (command.cmd === "watchObjects" && Array.isArray(command.models)) {
    client.objects = command.models.map((pair) => pair[0]).filter(Boolean);
  } else if (command.cmd === "setWaypoint") {
    companionWaypoint = { x: command.x, y: command.y };
    console.log(`[mock] setWaypoint ${round(command.x)}, ${round(command.y)}`);
  } else if (command.cmd === "clearWaypoint") {
    companionWaypoint = null;
    console.log("[mock] clearWaypoint");
  }
  if (command.cmd === "watchStats") {
    console.log(`[mock] client ${client.id} watchStats ${client.stats.length} pairs`);
  } else if (command.cmd === "watchObjects") {
    console.log(`[mock] client ${client.id} watchObjects ${client.objects.length} models`);
  }
}

function encodeFrame(payload, opcode = 0x1) {
  const length = payload.length;
  let header;
  if (length < 126) {
    header = Buffer.from([0x80 | opcode, length]);
  } else if (length < 65536) {
    header = Buffer.alloc(4);
    header[0] = 0x80 | opcode;
    header[1] = 126;
    header.writeUInt16BE(length, 2);
  } else {
    header = Buffer.alloc(10);
    header[0] = 0x80 | opcode;
    header[1] = 127;
    header.writeUInt32BE(Math.floor(length / 2 ** 32), 2);
    header.writeUInt32BE(length >>> 0, 6);
  }
  return Buffer.concat([header, payload]);
}

function sendFrame(client, opcode, payload) {
  if (client.closed || client.socket.destroyed) return;
  try {
    client.socket.write(encodeFrame(payload, opcode));
  } catch (error) {
    console.log(`[mock] client ${client.id} write error: ${error.message}`);
  }
}

// --online: act like the plugin in Red Dead Online, which sends only a paused notice.
const ONLINE = process.argv.includes("--online");
const VERSION = "mock";

setInterval(() => {
  const now = Date.now();
  for (const client of clients) {
    const state = JSON.stringify(ONLINE ? { type: "paused", reason: "online", version: VERSION, protocol: 1 } : makeState(client, now));
    sendFrame(client, 0x1, Buffer.from(state));
    if (!client.stateSent) {
      client.stateSent = true;
      console.log(`[mock] client ${client.id} first state ${Buffer.byteLength(state)} bytes`);
    }
  }
}, TICK_MS);

server.listen(PORT, "0.0.0.0", () => {
  console.log(`[mock] RDR2 companion mock listening on ws://0.0.0.0:${PORT}`);
  console.log("[mock] rider looping around Valentine · 5 updates/sec");
});
