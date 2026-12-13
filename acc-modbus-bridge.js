#!/usr/bin/env node
'use strict';

/**
 * ════════════════════════════════════════════════════════════
 *  ACC Automation — Modbus Bridge  v3.1
 *  accautomation.ca
 * ════════════════════════════════════════════════════════════
 *
 *  Bridges a Modbus master (TCP or Serial RTU) to any ACC
 *  Automation browser scene via WebSocket.  Also supports
 *  multiple ACC Modbus Poll browser clients simultaneously.
 *
 *  Modes:  --mode tcp   (default)
 *          --mode rtu
 *          --mode both  (TCP and RTU simultaneously, shared data image)
 *
 *  WebSocket clients are identified by their FIRST message:
 *    { type:'poll-connect' }   → Poll client  (multiple allowed)
 *    anything else             → Scene client (single, last wins)
 *
 *  Data image — 16 entries per table:
 *
 *    Coils             00001–00016   Master/Poll R/W  →  pushed to scene
 *    Discrete Inputs   10001–10016   Master R          ←  pushed from scene
 *    Input Registers   30001–30016   Master R          ←  pushed from scene
 *    Holding Registers 40001–40016   Master/Poll R/W  →  pushed to scene
 *
 *  Scene → Bridge  (WebSocket JSON):
 *    { type:'scene-update', sceneId:'...', discreteInputs:[...], inputRegisters:[...] }
 *
 *  Bridge → Scene  (WebSocket JSON):
 *    { type:'bridge-update', coils:[...], holdingRegisters:[...] }
 *
 *  Poll client → Bridge:
 *    { type:'poll-connect' }                            — identify as poll client
 *    { type:'poll-read' }                               — request snapshot
 *    { type:'poll-write', table:'coils',            address:0, value:true  }
 *    { type:'poll-write', table:'holdingRegisters', address:0, value:1234  }
 *
 *  Bridge → Poll client (pushed on every db change + on poll-read):
 *    { type:'poll-data', coils:[...], discreteInputs:[...],
 *      holdingRegisters:[...], inputRegisters:[...], ts:Date.now() }
 *
 *  Function codes:  FC01 FC02 FC03 FC04 FC05 FC06 FC15 FC16
 *
 *  ── Usage ────────────────────────────────────────────────
 *  TCP only (default):
 *    node acc-modbus-bridge.js
 *    node acc-modbus-bridge.js --modbus-port 5020   (no elevation needed)
 *
 *  RTU only:
 *    node acc-modbus-bridge.js --mode rtu --serial-port COM3
 *    node acc-modbus-bridge.js --mode rtu --serial-port /dev/ttyUSB0 --baud 19200
 *
 *  Both simultaneously (shared data image):
 *    node acc-modbus-bridge.js --mode both --serial-port COM3
 *
 *  List available serial ports:
 *    node acc-modbus-bridge.js --list-ports
 *
 *  All options:
 *    --mode          tcp | rtu | both         (default: tcp)
 *    --modbus-port   TCP listen port          (default: 502)
 *    --ws-port       WebSocket listen port    (default: 8502)
 *    --serial-port   COM port / device path   (required for rtu/both)
 *    --baud          Baud rate                (default: 9600)
 *    --parity        none | even | odd        (default: none)
 *    --stop-bits     1 | 2                    (default: 1)
 *    --data-bits     7 | 8                    (default: 8)
 *    --unit-id       RTU slave address 1-247  (default: 1)
 *    --list-ports    Print serial ports and exit
 *    --verbose       Log every Modbus write (default: only writes that change a value)
 *    --ws-host       WebSocket listen address (default: 127.0.0.1)
 *                    127.0.0.1 = this PC only.  0.0.0.0 = whole network.
 *    --allow-origin  Extra web page origin allowed to connect to the
 *                    WebSocket (repeatable, or comma-separated).
 *                    "null" = pages opened from a local file.
 *                    "*"    = any origin (not recommended).
 *
 *  WebSocket security (v3.1):
 *    Browsers let any web page connect to ws://127.0.0.1, so the bridge
 *    only accepts browser connections from these origins by default:
 *      https://accautomation.ca, https://www.accautomation.ca,
 *      http(s)://localhost, http(s)://127.0.0.1, http(s)://[::1]  (any port)
 *    Non-browser clients (no Origin header) are accepted.
 *    The Modbus TCP side is unchanged and still listens on 0.0.0.0.
 *
 *  Elevation note (port 502):
 *    Linux/Mac:  sudo node acc-modbus-bridge.js
 *    Windows:    Run terminal as Administrator
 *    Workaround: node acc-modbus-bridge.js --modbus-port 5020
 *
 *  Dependencies:
 *    npm install ws serialport
 * ════════════════════════════════════════════════════════════
 */

const net = require('net');
const { WebSocketServer } = require('ws');

// serialport loaded on demand — only required for rtu / both modes
let SerialPort;

// ════════════════════════════════════════════════════════════
//  COMMAND-LINE ARGUMENTS
// ════════════════════════════════════════════════════════════
function getArg(flag, defaultVal) {
  const i = process.argv.indexOf(flag);
  return (i !== -1 && process.argv[i + 1] !== undefined)
    ? process.argv[i + 1]
    : defaultVal;
}
function getArgInt(flag, defaultVal) {
  const v = parseInt(getArg(flag, String(defaultVal)), 10);
  return isNaN(v) ? defaultVal : v;
}
function hasFlag(flag) { return process.argv.includes(flag); }

const MODE        = getArg('--mode', 'tcp').toLowerCase();  // tcp | rtu | both
const MODBUS_PORT = getArgInt('--modbus-port', 502);
const WS_PORT     = getArgInt('--ws-port', 8502);
const SERIAL_PORT = getArg('--serial-port', null);
const BAUD        = getArgInt('--baud', 9600);
const PARITY      = getArg('--parity', 'none');             // none | even | odd
const STOP_BITS   = getArgInt('--stop-bits', 1);
const DATA_BITS   = getArgInt('--data-bits', 8);
const UNIT_ID     = getArgInt('--unit-id', 1);              // RTU slave address
const LIST_PORTS  = hasFlag('--list-ports');
const WS_HOST     = getArg('--ws-host', '127.0.0.1');
const VERBOSE     = hasFlag('--verbose');   // log every Modbus write, even when nothing changed

// ── WebSocket origin allow-list ─────────────────────────────
function getArgAll(flag) {
  const out = [];
  process.argv.forEach((a, i) => {
    if (a === flag && process.argv[i + 1] !== undefined)
      process.argv[i + 1].split(',').forEach(v => { v = v.trim(); if (v) out.push(v); });
  });
  return out;
}
const DEFAULT_ORIGINS = ['https://accautomation.ca', 'https://www.accautomation.ca'];
const EXTRA_ORIGINS   = getArgAll('--allow-origin').map(o => o === 'null' || o === '*' ? o : o.replace(/\/+$/, '').toLowerCase());
const ALLOW_ANY_ORIGIN = EXTRA_ORIGINS.includes('*');
const LOCAL_ORIGIN_RE  = /^https?:\/\/(localhost|127\.0\.0\.1|\[::1\])(:\d+)?$/i;

function isOriginAllowed(origin) {
  if (origin === undefined || origin === '') return true;   // non-browser client
  if (ALLOW_ANY_ORIGIN) return true;
  const o = origin === 'null' ? 'null' : origin.toLowerCase();
  if (o === 'null') return EXTRA_ORIGINS.includes('null');
  return DEFAULT_ORIGINS.includes(o) || LOCAL_ORIGIN_RE.test(o) || EXTRA_ORIGINS.includes(o);
}
const TABLE_SIZE  = 16;

// RTU inter-frame silence: 3.5 character times in ms (min 2 ms)
// 3.5 chars × 11 bits/char × 1000 ms/s ÷ baud = 38500 / baud
const RTU_TIMEOUT_MS = Math.max(2, Math.ceil(38500 / BAUD));

// ════════════════════════════════════════════════════════════
//  DATA IMAGE  (shared by all active interfaces)
// ════════════════════════════════════════════════════════════
const db = {
  coils:            new Array(TABLE_SIZE).fill(false),  // master R/W → scene
  discreteInputs:   new Array(TABLE_SIZE).fill(false),  // scene      → master R
  holdingRegisters: new Array(TABLE_SIZE).fill(0),      // master R/W → scene
  inputRegisters:   new Array(TABLE_SIZE).fill(0),      // scene      → master R
};

// ════════════════════════════════════════════════════════════
//  WEBSOCKET  — single active scene + multiple poll clients
// ════════════════════════════════════════════════════════════
let activeScene   = null;
let activeSceneId = null;
const pollClients = new Set();

function sendToScene(msg) {
  if (activeScene && activeScene.readyState === 1 /* OPEN */)
    activeScene.send(JSON.stringify(msg));
}

function pushOutputsToScene() {
  sendToScene({
    type:             'bridge-update',
    coils:            [...db.coils],
    holdingRegisters: [...db.holdingRegisters],
  });
}

function buildPollSnapshot() {
  return {
    type:             'poll-data',
    coils:            [...db.coils],
    discreteInputs:   [...db.discreteInputs],
    holdingRegisters: [...db.holdingRegisters],
    inputRegisters:   [...db.inputRegisters],
    ts:               Date.now(),
  };
}

function pushToPollClients() {
  if (pollClients.size === 0) return;
  const data = JSON.stringify(buildPollSnapshot());
  pollClients.forEach(ws => { if (ws.readyState === 1) ws.send(data); });
}

function handleSceneMessage(ws, msg) {
  if (msg.type !== 'scene-update') return;
  if (msg.sceneId && msg.sceneId !== activeSceneId) {
    activeSceneId = msg.sceneId;
    log('WS', `Scene ID: ${activeSceneId}`);
  }
  let changed = false;
  if (Array.isArray(msg.discreteInputs)) {
    msg.discreteInputs.forEach((v, i) => { if (i < TABLE_SIZE) db.discreteInputs[i] = !!v; });
    changed = true;
  }
  if (Array.isArray(msg.inputRegisters)) {
    msg.inputRegisters.forEach((v, i) => { if (i < TABLE_SIZE) db.inputRegisters[i] = clampWord(v); });
    changed = true;
  }
  // Scene pushes its output states (Y1 -> coils[0]) when running standalone.
  // Update db.coils and notify poll clients, but do NOT call pushOutputsToScene()
  // that would echo the value back and create a feedback loop.
  if (Array.isArray(msg.coils)) {
    msg.coils.forEach((v, i) => { if (i < TABLE_SIZE) db.coils[i] = !!v; });
    changed = true;
  }
  if (changed) pushToPollClients();
}

function handlePollMessage(ws, msg) {
  if (msg.type === 'poll-read') {
    if (ws.readyState === 1) ws.send(JSON.stringify(buildPollSnapshot()));
  } else if (msg.type === 'poll-write') {
    const { table, address, value } = msg;
    if (table === 'coils' && address >= 0 && address < TABLE_SIZE) {
      db.coils[address] = !!value;
      pushOutputsToScene();
      pushToPollClients();
      log('POLL', `Coil[${address+1}] = ${!!value}`);
    } else if (table === 'holdingRegisters' && address >= 0 && address < TABLE_SIZE) {
      db.holdingRegisters[address] = clampWord(value);
      pushOutputsToScene();
      pushToPollClients();
      log('POLL', `HR[${address+1}] = ${clampWord(value)}`);
    }
  }
}

function startWebSocketServer() {
  const wss = new WebSocketServer({
    host: WS_HOST,
    port: WS_PORT,
    verifyClient: (info) => {
      const origin = info.origin;
      if (isOriginAllowed(origin)) return true;
      log('WS', `Refused connection from web page origin "${origin}"`);
      if (origin === 'null')
        log('WS', '  Page opened from a local file? Restart with  --allow-origin null');
      else
        log('WS', `  If you trust this page, restart with  --allow-origin ${origin}`);
      return false;
    },
  });

  wss.on('listening', () => {
    log('WS', `Listening on ws://${WS_HOST}:${WS_PORT}` +
      (WS_HOST === '127.0.0.1' || WS_HOST === 'localhost' ? '  (this PC only)' : '  (network)'));
    log('WS', `Allowed web origins: ${ALLOW_ANY_ORIGIN ? 'ANY (--allow-origin *)' :
      [...DEFAULT_ORIGINS, 'localhost', ...EXTRA_ORIGINS].join(', ')}`);
  });

  wss.on('connection', (ws, req) => {
    const ip = req.socket.remoteAddress;
    let clientType = null;  // determined by first message: 'scene' | 'poll'

    ws.on('message', (raw) => {
      let msg;
      try { msg = JSON.parse(raw.toString()); } catch { return; }

      // ── Identify client on first message ─────────────────
      if (!clientType) {
        if (msg.type === 'poll-connect') {
          clientType = 'poll';
          pollClients.add(ws);
          log('WS', `Poll client connected from ${ip}  (${pollClients.size} active)`);
          if (ws.readyState === 1) ws.send(JSON.stringify(buildPollSnapshot()));
          return;
        } else {
          // Scene client — single active, last wins
          clientType = 'scene';
          if (activeScene && activeScene !== ws) {
            log('WS', `Replacing previous scene — new connection from ${ip}`);
            activeScene.close(1000, 'Replaced by new connection');
          }
          activeScene = ws; activeSceneId = null;
          log('WS', `Scene connected from ${ip}`);
          pushOutputsToScene();
          // Fall through to handle this first message normally
        }
      }

      // ── Route ongoing messages ────────────────────────────
      if      (clientType === 'poll')  handlePollMessage(ws, msg);
      else if (clientType === 'scene') handleSceneMessage(ws, msg);
    });

    ws.on('close', () => {
      if (clientType === 'poll') {
        pollClients.delete(ws);
        log('WS', `Poll client disconnected  (${pollClients.size} remaining)`);
      } else if (clientType === 'scene' && activeScene === ws) {
        activeScene = null; activeSceneId = null;
        log('WS', 'Scene disconnected');
      }
    });

    ws.on('error', (err) => {
      log('WS', `WS error: ${err.message}`);
      if (clientType === 'scene' && activeScene === ws) { activeScene = null; activeSceneId = null; }
    });
  });

  wss.on('error', (err) => log('WS', `Server error: ${err.message}`));
}

// ════════════════════════════════════════════════════════════
//  MODBUS TCP SERVER
// ════════════════════════════════════════════════════════════
function startTcpServer() {
  const server = net.createServer((socket) => {
    const peer = `${socket.remoteAddress}:${socket.remotePort}`;
    log('TCP', `Master connected: ${peer}`);
    let rxBuf = Buffer.alloc(0);

    socket.on('data', (chunk) => {
      rxBuf = Buffer.concat([rxBuf, chunk]);
      while (rxBuf.length >= 6) {
        const frameLen = 6 + rxBuf.readUInt16BE(4);
        if (rxBuf.length < frameLen) break;
        handleTcpFrame(socket, rxBuf.slice(0, frameLen));
        rxBuf = rxBuf.slice(frameLen);
      }
    });

    socket.on('close', () => log('TCP', `Master disconnected: ${peer}`));
    socket.on('error', (err) => log('TCP', `Socket error (${peer}): ${err.message}`));
  });

  server.listen(MODBUS_PORT, '0.0.0.0', () => {
    log('TCP', `Listening on 0.0.0.0:${MODBUS_PORT}`);
  });

  server.on('error', (err) => {
    if      (err.code === 'EACCES')     console.error(elevationError(MODBUS_PORT));
    else if (err.code === 'EADDRINUSE') console.error(`\n  ERROR: Port ${MODBUS_PORT} is already in use.\n`);
    else                                console.error(`\n  TCP server error: ${err.message}\n`);
    process.exit(1);
  });
}

function handleTcpFrame(socket, frame) {
  // MBAP: TransID(2) ProtoID(2) Length(2) UnitID(1) FC(1) Data(...)
  const transId = frame.readUInt16BE(0);
  const unitId  = frame[6];
  const pdu     = frame.slice(7);   // FC byte + data
  const fc      = pdu[0];

  let responsePDU;
  try   { responsePDU = routeFC(fc, pdu, 'TCP'); }
  catch (err) { responsePDU = makeException(fc, err.modbusException || 0x04); }

  const response = Buffer.alloc(7 + responsePDU.length);
  response.writeUInt16BE(transId, 0);
  response.writeUInt16BE(0, 2);
  response.writeUInt16BE(1 + responsePDU.length, 4);
  response[6] = unitId;
  responsePDU.copy(response, 7);
  socket.write(response);
}

// ════════════════════════════════════════════════════════════
//  MODBUS RTU SERVER
// ════════════════════════════════════════════════════════════
function startRtuServer() {
  if (!SERIAL_PORT) {
    console.error('\n  ERROR: --serial-port is required for RTU mode.');
    console.error('  Example: node acc-modbus-bridge.js --mode rtu --serial-port COM3');
    console.error('  Tip:     node acc-modbus-bridge.js --list-ports\n');
    process.exit(1);
  }

  const port = new SerialPort({
    path:     SERIAL_PORT,
    baudRate: BAUD,
    parity:   PARITY,
    stopBits: STOP_BITS,
    dataBits: DATA_BITS,
    autoOpen: false,
  });

  port.open((err) => {
    if (err) {
      console.error(`\n  ERROR: Could not open ${SERIAL_PORT} — ${err.message}\n`);
      process.exit(1);
    }
    log('RTU', `Opened ${SERIAL_PORT}  ${BAUD} ${DATA_BITS}-${PARITY.charAt(0).toUpperCase()}-${STOP_BITS}  Unit ID: ${UNIT_ID}`);
    log('RTU', `Inter-frame timeout: ${RTU_TIMEOUT_MS} ms`);
  });

  let rtuBuf   = Buffer.alloc(0);
  let rtuTimer = null;

  port.on('data', (chunk) => {
    rtuBuf = Buffer.concat([rtuBuf, chunk]);
    clearTimeout(rtuTimer);

    // Wait for inter-character silence before processing frame
    rtuTimer = setTimeout(() => {
      const frame = rtuBuf;
      rtuBuf = Buffer.alloc(0);
      if (frame.length < 4) return;  // addr(1) + fc(1) + crc(2) = 4 bytes minimum

      // CRC check
      const data        = frame.slice(0, -2);
      const crcReceived = frame.readUInt16LE(frame.length - 2);
      if (crc16(data) !== crcReceived) {
        log('RTU', `CRC error — discarding ${frame.length} byte frame`);
        return;
      }

      const addr = frame[0];

      // Ignore frames addressed to other slaves
      if (addr !== UNIT_ID && addr !== 0) return;

      // Broadcast (addr 0) → process but send no response per spec
      const sendResponse = (addr !== 0);
      const pdu = frame.slice(1, -2);  // strip address byte and CRC
      const fc  = pdu[0];

      let responsePDU;
      try   { responsePDU = routeFC(fc, pdu, 'RTU'); }
      catch (err) {
        if (!sendResponse) return;
        responsePDU = makeException(fc, err.modbusException || 0x04);
      }

      if (!sendResponse) return;

      // RTU response: UnitID(1) + PDU + CRC(2)
      const body   = Buffer.concat([Buffer.from([UNIT_ID]), responsePDU]);
      const crcBuf = Buffer.alloc(2);
      crcBuf.writeUInt16LE(crc16(body), 0);
      port.write(Buffer.concat([body, crcBuf]));
    }, RTU_TIMEOUT_MS);
  });

  port.on('error', (err) => log('RTU', `Port error: ${err.message}`));
  port.on('close', ()    => log('RTU', 'Port closed'));
}

// ════════════════════════════════════════════════════════════
//  FC ROUTER  (shared by TCP and RTU)
// ════════════════════════════════════════════════════════════
function routeFC(fc, pdu, source) {
  switch (fc) {
    case 0x01: return fc01ReadCoils(pdu);
    case 0x02: return fc02ReadDiscreteInputs(pdu);
    case 0x03: return fc03ReadHoldingRegisters(pdu);
    case 0x04: return fc04ReadInputRegisters(pdu);
    case 0x05: return fc05WriteSingleCoil(pdu, source);
    case 0x06: return fc06WriteSingleRegister(pdu, source);
    case 0x0F: return fc15WriteMultipleCoils(pdu, source);
    case 0x10: return fc16WriteMultipleRegisters(pdu, source);
    default:
      log(source, `Unsupported FC 0x${fc.toString(16).padStart(2,'0')}`);
      throwMbException(0x01);  // Illegal Function
  }
}

// ════════════════════════════════════════════════════════════
//  FUNCTION CODE HANDLERS
// ════════════════════════════════════════════════════════════
function fc01ReadCoils(pdu) {
  const { start, count } = parseRead(pdu);
  const byteCount = Math.ceil(count / 8);
  const res = Buffer.alloc(2 + byteCount, 0);
  res[0] = 0x01; res[1] = byteCount;
  for (let i = 0; i < count; i++)
    if (db.coils[start + i]) res[2 + Math.floor(i/8)] |= (1 << (i % 8));
  return res;
}

function fc02ReadDiscreteInputs(pdu) {
  const { start, count } = parseRead(pdu);
  const byteCount = Math.ceil(count / 8);
  const res = Buffer.alloc(2 + byteCount, 0);
  res[0] = 0x02; res[1] = byteCount;
  for (let i = 0; i < count; i++)
    if (db.discreteInputs[start + i]) res[2 + Math.floor(i/8)] |= (1 << (i % 8));
  return res;
}

function fc03ReadHoldingRegisters(pdu) {
  const { start, count } = parseRead(pdu);
  const res = Buffer.alloc(2 + count * 2);
  res[0] = 0x03; res[1] = count * 2;
  for (let i = 0; i < count; i++)
    res.writeUInt16BE(db.holdingRegisters[start + i] & 0xFFFF, 2 + i*2);
  return res;
}

function fc04ReadInputRegisters(pdu) {
  const { start, count } = parseRead(pdu);
  const res = Buffer.alloc(2 + count * 2);
  res[0] = 0x04; res[1] = count * 2;
  for (let i = 0; i < count; i++)
    res.writeUInt16BE(db.inputRegisters[start + i] & 0xFFFF, 2 + i*2);
  return res;
}

function fc05WriteSingleCoil(pdu, source) {
  const addr  = pdu.readUInt16BE(1);
  const value = pdu.readUInt16BE(3);
  if (addr >= TABLE_SIZE)                    throwMbException(0x02);
  if (value !== 0xFF00 && value !== 0x0000) throwMbException(0x03);
  const changed = db.coils[addr] !== (value === 0xFF00);
  db.coils[addr] = (value === 0xFF00);
  pushOutputsToScene();
  pushToPollClients();
  if (changed || VERBOSE) log(source, `FC05  Coil[${addr+1}] = ${db.coils[addr]}`);
  return Buffer.from(pdu);
}

function fc06WriteSingleRegister(pdu, source) {
  const addr  = pdu.readUInt16BE(1);
  const value = pdu.readUInt16BE(3);
  if (addr >= TABLE_SIZE) throwMbException(0x02);
  const changed = db.holdingRegisters[addr] !== value;
  db.holdingRegisters[addr] = value;
  pushOutputsToScene();
  pushToPollClients();
  if (changed || VERBOSE) log(source, `FC06  HR[${addr+1}] = ${value}`);
  return Buffer.from(pdu);
}

function fc15WriteMultipleCoils(pdu, source) {
  const start = pdu.readUInt16BE(1);
  const count = pdu.readUInt16BE(3);
  validateWrite(start, count);
  let changed = false;
  for (let i = 0; i < count; i++) {
    const v = !!((pdu[6 + Math.floor(i/8)] >> (i % 8)) & 1);
    if (db.coils[start + i] !== v) changed = true;
    db.coils[start + i] = v;
  }
  pushOutputsToScene();
  pushToPollClients();
  if (changed || VERBOSE) log(source, `FC15  Coils[${start+1}–${start+count}] written`);
  const res = Buffer.alloc(5);
  res[0] = 0x0F; res.writeUInt16BE(start, 1); res.writeUInt16BE(count, 3);
  return res;
}

function fc16WriteMultipleRegisters(pdu, source) {
  const start = pdu.readUInt16BE(1);
  const count = pdu.readUInt16BE(3);
  validateWrite(start, count);
  let changed = false;
  for (let i = 0; i < count; i++) {
    const v = pdu.readUInt16BE(6 + i*2);
    if (db.holdingRegisters[start + i] !== v) changed = true;
    db.holdingRegisters[start + i] = v;
  }
  pushOutputsToScene();
  pushToPollClients();
  if (changed || VERBOSE) log(source, `FC16  HR[${start+1}–${start+count}] written`);
  const res = Buffer.alloc(5);
  res[0] = 0x10; res.writeUInt16BE(start, 1); res.writeUInt16BE(count, 3);
  return res;
}

// ════════════════════════════════════════════════════════════
//  RTU CRC16 (polynomial 0xA001)
// ════════════════════════════════════════════════════════════
function crc16(buf) {
  let crc = 0xFFFF;
  for (let i = 0; i < buf.length; i++) {
    crc ^= buf[i];
    for (let j = 0; j < 8; j++)
      crc = (crc & 1) ? ((crc >>> 1) ^ 0xA001) : (crc >>> 1);
  }
  return crc;
}

// ════════════════════════════════════════════════════════════
//  HELPERS
// ════════════════════════════════════════════════════════════
function parseRead(pdu) {
  const start = pdu.readUInt16BE(1);
  const count = pdu.readUInt16BE(3);
  if (start < 0 || count < 1 || start + count > TABLE_SIZE) throwMbException(0x02);
  return { start, count };
}
function validateWrite(start, count) {
  if (start < 0 || count < 1 || start + count > TABLE_SIZE) throwMbException(0x02);
}
function throwMbException(code) {
  const err = new Error(`Modbus exception 0x${code.toString(16)}`);
  err.modbusException = code;
  throw err;
}
function makeException(fc, code) { return Buffer.from([fc | 0x80, code]); }
function clampWord(v) { return Math.max(0, Math.min(0xFFFF, Math.round(Number(v) || 0))); }
function log(tag, msg) {
  const t = new Date().toTimeString().slice(0, 8);
  console.log(`${t}  [${tag.padEnd(6)}]  ${msg}`);
}
function elevationError(port) {
  return `\n  ERROR: Port ${port} requires elevated privileges.\n` +
         `  Linux/Mac : sudo node acc-modbus-bridge.js\n` +
         `  Windows   : Run terminal as Administrator\n` +
         `  Workaround: node acc-modbus-bridge.js --modbus-port 5020\n`;
}

// ════════════════════════════════════════════════════════════
//  --list-ports
// ════════════════════════════════════════════════════════════
async function listPorts() {
  try {
    SerialPort = require('serialport').SerialPort;
  } catch {
    console.error('\n  ERROR: serialport not installed.  Run: npm install serialport\n');
    return;
  }
  try {
    const ports = await SerialPort.list();
    if (ports.length === 0) {
      console.log('\n  No serial ports found.\n');
    } else {
      console.log('\n  Available serial ports:\n');
      ports.forEach(p => {
        const desc = [p.manufacturer, p.serialNumber, p.pnpId]
          .filter(Boolean).join(' | ') || 'no description';
        console.log(`    ${p.path.padEnd(20)}  ${desc}`);
      });
      console.log('');
    }
  } catch (err) {
    console.error(`\n  ERROR: could not list serial ports — ${err.message}\n`);
  }
}

// ════════════════════════════════════════════════════════════
//  LAN IP DETECTION
// ════════════════════════════════════════════════════════════
function getLanIP() {
  const os = require('os');
  const ifaces = os.networkInterfaces();
  for (const name of Object.keys(ifaces)) {
    for (const iface of ifaces[name]) {
      // Skip loopback and non-IPv4
      if (iface.family !== 'IPv4' || iface.internal) continue;
      return iface.address;
    }
  }
  return '(unknown)';
}

// ════════════════════════════════════════════════════════════
//  BANNER
// ════════════════════════════════════════════════════════════
function printBanner() {
  const lanIP = getLanIP();
  console.log('');
  console.log('  ╔══════════════════════════════════════════════╗');
  console.log('  ║   ACC Automation — Modbus Bridge  v3.1       ║');
  console.log('  ║   accautomation.ca                           ║');
  console.log('  ╠══════════════════════════════════════════════╣');
  if (MODE === 'tcp'  || MODE === 'both') {
    console.log(`  ║   Modbus TCP   →  ${(lanIP+':'+MODBUS_PORT).padEnd(27)}║`);
    console.log(`  ║   (PLC target) →  ${lanIP.padEnd(27)}║`);
  }
  if (MODE === 'rtu'  || MODE === 'both') {
    const rtuStr = `${SERIAL_PORT||'(not set)'}  ${BAUD} ${DATA_BITS}-${PARITY.charAt(0).toUpperCase()}-${STOP_BITS}  ID:${UNIT_ID}`;
    console.log(`  ║   Modbus RTU   →  ${rtuStr.padEnd(27)}║`);
  }
  const wsStr = `ws://${WS_HOST}:${WS_PORT}`;
  console.log(`  ║   WebSocket    →  ${wsStr.padEnd(27)}║`);
  console.log('  ╠══════════════════════════════════════════════╣');
  console.log('  ║   16 Coils · 16 DI · 16 IR · 16 HR           ║');
  console.log('  ║   FC: 01 02 03 04 05 06 15 16                ║');
  console.log('  ╚══════════════════════════════════════════════╝');
  console.log('');
}

// ════════════════════════════════════════════════════════════
//  MAIN
// ════════════════════════════════════════════════════════════
(async () => {
  if (LIST_PORTS) { await listPorts(); process.exit(0); }

  if (!['tcp', 'rtu', 'both'].includes(MODE)) {
    console.error(`\n  ERROR: --mode must be tcp, rtu, or both.  Got: "${MODE}"\n`);
    process.exit(1);
  }

  if (MODE === 'rtu' || MODE === 'both') {
    try {
      SerialPort = require('serialport').SerialPort;
    } catch {
      console.error('\n  ERROR: serialport package not installed.  Run: npm install serialport\n');
      process.exit(1);
    }
  }

  printBanner();
  startWebSocketServer();
  if (MODE === 'tcp'  || MODE === 'both') startTcpServer();
  if (MODE === 'rtu'  || MODE === 'both') startRtuServer();
})();
