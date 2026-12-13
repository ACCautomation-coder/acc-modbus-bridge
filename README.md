# ACC Automation — Modbus Bridge
**accautomation.ca** · version 3.1 · MIT licence

A Node.js bridge that connects any Modbus TCP or Modbus RTU master (a real PLC, the Do-More Designer simulator, SCADA, or a test tool) to the 3D scenes of the free **[ACC PLC Simulator](https://accautomation.ca/simulator/)** and to the ACC Modbus Poll tool, over a local WebSocket.

Program a Click, BRX/Do-More or Productivity PLC (or any Modbus master), point it at this bridge, and watch a 3D conveyor, tank, traffic light or control panel respond in your browser — no field wiring needed.

- **ACC PLC Simulator** (free, runs in the browser): https://accautomation.ca/simulator/
- **3D scene guide and I/O maps:** https://accautomation.ca/simulator/acc-scene-help.html
- **Walkthrough:** [Control 3D PLC Scenes with Zero Hardware](https://accautomation.ca/control-3d-plc-scenes-with-zero-hardware-heres-how/)
- **Video tutorials:** https://www.youtube.com/@ACCautomation

**Download v3.1** (same zip, either place):
- From the website: https://accautomation.ca/simulator/acc-modbus-bridge.zip (also the ↓ icon in any scene's **⬡ MODBUS** panel)
- From GitHub: [Releases → acc-modbus-bridge.zip](https://github.com/ACCautomation-coder/acc-modbus-bridge/releases/latest)

---

## Files in This Package

| File | Description |
|---|---|
| `acc-modbus-bridge.js` | Node.js bridge — Modbus TCP server, RTU server, WebSocket hub |
| `acc-modbus-poll.html` | Browser-based Modbus Poll tool — read/write all 64 addresses |
| `install.bat` | Windows installer — double-click after extracting |
| `install.command` | macOS installer |
| `package.json` | npm dependency manifest |
| `README.md` | This file |
| `LICENSE` | MIT licence |
| `CHANGELOG.md` | Version history |

The 3D scenes themselves are part of the ACC PLC Simulator at https://accautomation.ca/simulator/ — open them there.

---

## Platform Support

| Platform | Bridge | Installer | Status |
|---|---|---|---|
| Windows 10 / 11 | Fully supported | `install.bat` | Tested |
| macOS | Fully supported | `install.command` | Community-tested — see note below |
| iOS / iPadOS | Not supported | — | Browser scenes work; bridge cannot run on iOS |
| Android | Not supported | — | Browser scenes work; bridge cannot run on Android |

> **macOS note:** The macOS installer (`install.command`) has not been independently
> verified by ACC Automation as we do not have access to a Mac for testing. The script
> is structurally identical to the Windows installer and uses standard bash and Node.js —
> both of which are well-supported on macOS. If you are a Mac user and encounter any
> issues, please leave a comment at **accautomation.ca** or reach out via YouTube
> **@ACCautomation** so we can improve it. Community feedback is welcome and appreciated.

---

## Required Software

### 1. Node.js
The bridge runs on Node.js. Install the **LTS (Long Term Support)** version.

**Download:** https://nodejs.org

- Choose the **Windows Installer (.msi)** for Windows
- Accept all defaults during installation
- After installation, verify by opening a terminal and running:
  ```
  node --version
  ```
  You should see a version number such as `v20.11.0` or higher.

---

### 2. USB-to-Serial Adapter *(RTU mode only)*
Required only if you are connecting a PLC via **Modbus RTU** (RS-485 or RS-232).
Not needed for Modbus TCP.

Recommended adapters:

| Adapter | Interface | Link |
|---|---|---|
| AutomationDirect USB-485M | RS-485 | https://www.automationdirect.com |
| FTDI USB-RS485-WE | RS-485 | https://ftdichip.com/products/usb-rs485-we-1800-bt |
| FTDI US232R | RS-232 | https://ftdichip.com |

Any adapter that creates a standard COM port in Windows Device Manager will work. FTDI-based adapters are recommended for reliability.

---

## Installation

### Step 1 — Create a folder
Create a folder anywhere on your PC for the bridge files. For example:
```
C:\ACC\modbus-bridge\
```

### Step 2 — Copy files into the folder
Download `acc-modbus-bridge.zip` (from the **⬡ MODBUS** panel in any scene, from https://accautomation.ca/simulator/acc-modbus-bridge.zip, or from the [GitHub releases page](https://github.com/ACCautomation-coder/acc-modbus-bridge/releases/latest)) and extract it into the folder:
```
C:\ACC\modbus-bridge\
  ├── acc-modbus-bridge.js
  ├── acc-modbus-poll.html
  ├── install.bat
  ├── install.command
  ├── package.json
  ├── README.md
  ├── LICENSE
  └── CHANGELOG.md
```

### Step 3 — Open a terminal in the folder
In Windows Explorer, navigate to the folder, then:
- Click the address bar at the top
- Type `cmd` and press Enter

Or open **Command Prompt** or **PowerShell** and navigate manually:
```
cd C:\ACC\modbus-bridge
```

### Step 4 — Install dependencies
Run the following command **once**. This downloads the required packages (`ws` and `serialport`):
```
npm install
```

You should see output ending with something like:
```
added 47 packages in 12s
found 0 vulnerabilities
```

Installation is complete. You do not need to run `npm install` again unless you delete the `node_modules` folder.

---

## Running the Bridge

Open a terminal in the bridge folder and run one of the following commands depending on your setup.

### Modbus TCP Mode *(most common)*
```
node acc-modbus-bridge.js --modbus-port 5020
```
- Port `5020` is used here to avoid requiring Administrator privileges
- Use port `502` (standard Modbus port) if your PLC requires it — see **Elevation Note** below

### Modbus RTU Mode *(serial)*
```
node acc-modbus-bridge.js --mode rtu --serial-port COM3
```
Replace `COM3` with your actual COM port. To find available ports:
```
node acc-modbus-bridge.js --list-ports
```

### Both TCP and RTU Simultaneously *(shared data image)*
```
node acc-modbus-bridge.js --mode both --serial-port COM3 --modbus-port 5020
```

### Successful Startup
When the bridge starts correctly you will see:
```
  ╔══════════════════════════════════════════════╗
  ║   ACC Automation — Modbus Bridge  v3.1       ║
  ║   accautomation.ca                           ║
  ╠══════════════════════════════════════════════╣
  ║   Modbus TCP   →  192.168.1.50:5020          ║
  ║   (PLC target) →  192.168.1.50               ║
  ║   WebSocket    →  ws://127.0.0.1:8502        ║
  ╠══════════════════════════════════════════════╣
  ║   16 Coils · 16 DI · 16 IR · 16 HR          ║
  ║   FC: 01 02 03 04 05 06 15 16                ║
  ╚══════════════════════════════════════════════╝

12:34:56  [WS    ]  Listening on ws://127.0.0.1:8502  (this PC only)
12:34:56  [WS    ]  Allowed web origins: https://accautomation.ca, https://www.accautomation.ca, localhost
12:34:56  [TCP   ]  Listening on 0.0.0.0:5020
```
Leave this terminal window open while using the bridge. Point your PLC's Modbus TCP client at the **PLC target** address shown (your PC's network address) and the Modbus port.

---

## Elevation Note — Port 502

Port 502 is the standard Modbus TCP port. On Windows it requires the terminal to be run as Administrator. On Linux/Mac it requires `sudo`.

**Windows — Run as Administrator:**
- Right-click **Command Prompt** or **PowerShell** in the Start menu
- Select **Run as administrator**
- Navigate to the bridge folder and run with port 502:
  ```
  node acc-modbus-bridge.js
  ```

**Linux / Mac:**
```
sudo node acc-modbus-bridge.js
```

**Alternative — Use port 5020:**  
Most software Modbus masters (Modbus Poll, SCADA packages, Click PLC, etc.) allow you to specify a custom port. Using `--modbus-port 5020` avoids the elevation requirement entirely.

---

## Firewall Configuration *(Windows)*

Windows Firewall will block inbound connections from external PLCs by default. Run the following in an **elevated PowerShell** to open the bridge port:

```powershell
# For port 5020 (change to 502 if using standard port)
New-NetFirewallRule -DisplayName "ACC Modbus Bridge" `
  -Direction Inbound -Protocol TCP -LocalPort 5020 -Action Allow
```

Or configure manually:
1. Open **Windows Defender Firewall with Advanced Security**
2. Click **Inbound Rules → New Rule**
3. Select **Port → TCP → Specific local port: 5020**
4. Select **Allow the connection**
5. Apply to **Domain, Private, Public** as needed
6. Name it **ACC Modbus Bridge**

---

## All Command-Line Options

| Option | Description | Default |
|---|---|---|
| `--mode` | `tcp`, `rtu`, or `both` | `tcp` |
| `--modbus-port` | Modbus TCP listen port | `502` |
| `--ws-port` | WebSocket listen port | `8502` |
| `--serial-port` | COM port or device path | *(required for rtu/both)* |
| `--baud` | Baud rate | `9600` |
| `--parity` | `none`, `even`, or `odd` | `none` |
| `--stop-bits` | `1` or `2` | `1` |
| `--data-bits` | `7` or `8` | `8` |
| `--unit-id` | RTU slave address (1–247) | `1` |
| `--list-ports` | Print available serial ports and exit | — |
| `--verbose` | Log every Modbus write. By default only writes that change a value are logged, so a PLC polling every 100 ms doesn't flood the window | off |
| `--ws-host` | WebSocket listen address. `127.0.0.1` = this PC only; `0.0.0.0` = whole network | `127.0.0.1` |
| `--allow-origin` | Extra web page origin allowed to use the WebSocket. Repeat it or comma-separate. `null` = a page opened from a local file; `*` = any page (not recommended) | — |

---

## Modbus Data Image

The bridge maintains 16 entries in each of the four standard Modbus tables.

| Table | Address Range | Access | Direction |
|---|---|---|---|
| Coils | 00001–00016 | Master / Poll R/W | Written by master → pushed to scene |
| Discrete Inputs | 10001–10016 | Master Read Only | Written by scene → read by master |
| Input Registers | 30001–30016 | Master Read Only | Written by scene → read by master |
| Holding Registers | 40001–40016 | Master / Poll R/W | Written by master → pushed to scene |

### Panel Scene Mapping

| Modbus Address | Table | Maps To |
|---|---|---|
| 00001 | Coil | Y1 — Motor Run pilot light |
| 10001 | Discrete Input | X1 — Start pushbutton |
| 10002 | Discrete Input | X2 — Stop pushbutton (1 = closed / normal) |
| 10003 | Discrete Input | X3 — Jog pushbutton |

### Supported Function Codes

| FC | Name |
|---|---|
| FC01 | Read Coils |
| FC02 | Read Discrete Inputs |
| FC03 | Read Holding Registers |
| FC04 | Read Input Registers |
| FC05 | Write Single Coil |
| FC06 | Write Single Holding Register |
| FC15 | Write Multiple Coils |
| FC16 | Write Multiple Holding Registers |

---

## Connecting the ACC Panel Scene

1. Start the bridge
2. Open the control panel scene from https://accautomation.ca/simulator/ in Chrome or Edge, on the **same PC** as the bridge
3. Click the **⬡ MODBUS** button in the toolbar
4. Confirm the WebSocket URL is `ws://127.0.0.1:8502`
5. Click **CONNECT** — the badge turns amber and shows **MB LINKED**

The panel scene and Modbus master can now operate simultaneously. The master controls Y1 (Motor Run pilot light) by writing Coil 00001. The panel buttons update Discrete Inputs 10001–10003 in real time.

---

### Who controls the outputs?

- **Scene RUNNING** (its own built-in sequence): the scene drives its outputs and reports them to the bridge as coils, even while MB LINKED. Coil writes from the master are ignored until you press STOP in the scene.
- **Scene STOPPED and MB LINKED:** the Modbus master drives the outputs. The scene sends only its inputs (discrete inputs and input registers), never coil values, so it cannot overwrite the master's writes. Manual output toggles in the scene are off.
- **Pressing STOP** while linked hands the outputs straight back to the master's last coil values.

This needs the scene versions of 2026-12-13 or later (for example Control Panel v1.110, Traffic v1.110, Tank v1.111). Older scene versions blocked RUN while linked and could overwrite the master's coils when a button was pressed.

---

## Using the ACC Modbus Poll Tool

The poll tool lets you monitor and write all 64 Modbus addresses directly from the browser — no external software required.

1. Start the bridge
2. Open https://accautomation.ca/simulator/acc-modbus-poll.html in Chrome (can be open at the same time as the panel scene)
   - To use the copy in this package instead, open `acc-modbus-poll.html` from your disk and start the bridge with `--allow-origin null` (see **Security**)
3. Click **CONNECT**
4. All four tables update in real time as values change
5. **Coils** — click TOGGLE to flip ON/OFF
6. **Holding Registers** — click any value or WRITE to enter a new value (decimal or `0x` hex)
7. Discrete Inputs and Input Registers are read-only

Multiple poll windows can be open simultaneously.

---

## WebSocket Protocol Reference

For developers building additional ACC scenes or tools.

**Poll client → Bridge:**
```json
{ "type": "poll-connect" }
{ "type": "poll-read" }
{ "type": "poll-write", "table": "coils",            "address": 0, "value": true }
{ "type": "poll-write", "table": "holdingRegisters", "address": 0, "value": 1234 }
```

**Bridge → Poll client** *(pushed on every db change and on poll-read)*:
```json
{
  "type": "poll-data",
  "coils":            [false, false, ...],
  "discreteInputs":   [false, true,  ...],
  "holdingRegisters": [0, 0, ...],
  "inputRegisters":   [0, 0, ...],
  "ts": 1711900496000
}
```

**Scene → Bridge:**
```json
{
  "type":           "scene-update",
  "sceneId":        "control-panel",
  "discreteInputs": [false, true, false, ...],
  "inputRegisters": [0, 0, ...]
}
```

**Bridge → Scene:**
```json
{
  "type":             "bridge-update",
  "coils":            [false, false, ...],
  "holdingRegisters": [0, 0, ...]
}
```

Addresses are **0-indexed** in the WebSocket protocol. Modbus addresses displayed in the poll tool and scene are **1-based** (Modbus convention).

---

## Quick-Start Summary

```
npm install                                              ← one time only

node acc-modbus-bridge.js --list-ports                   ← find COM port
node acc-modbus-bridge.js --modbus-port 5020             ← TCP, no elevation
node acc-modbus-bridge.js --mode rtu --serial-port COM3  ← RTU serial
node acc-modbus-bridge.js --mode both --serial-port COM3 ← TCP + RTU
```

Then open a scene from https://accautomation.ca/simulator/ and/or the Modbus Poll tool in Chrome, on the same PC.

---

## Security

The bridge has two sides, and they are treated differently.

**Modbus side (TCP port 502/5020, RTU serial)** — open to your network, because your PLC has to reach it. Run the bridge only on a trusted network, never on a PC exposed to the internet, and allow the port only on private networks in Windows Firewall.

**WebSocket side (port 8502)** — used only by the browser scenes and the Poll tool. Since v3.1:

- It listens on **this PC only** (`127.0.0.1`). Browsers already block an https page such as accautomation.ca from reaching `ws://` on another computer, so the scene and the bridge need to be on the same PC anyway.
- It accepts browser connections only from **accautomation.ca** and **localhost** pages. Any web page you have open can try to connect to `ws://127.0.0.1`; without this check, an unrelated site could send fake Start/Stop inputs that a connected PLC would act on.
- Programs that are not browsers (no `Origin` header), such as your own Node or Python test tools, are accepted.

When the bridge refuses a page it prints the page's origin and the option that would allow it:

```
[WS    ]  Refused connection from web page origin "null"
[WS    ]    Page opened from a local file? Restart with  --allow-origin null
```

| You want to… | Start the bridge with |
|---|---|
| Use the Poll tool or a scene saved on your disk | `--allow-origin null` |
| Use a scene hosted on your own or your school's site | `--allow-origin https://your.site` |
| Reach the WebSocket from another computer (scene opened over plain http or from a file) | `--ws-host 0.0.0.0` plus the matching `--allow-origin`, and open port 8502 in the firewall |

**Chrome and Edge ask first.** Current versions of Chrome and Edge block a website from reaching programs on your own PC (such as this bridge) until you allow it. The first time a scene on accautomation.ca connects, allow the prompt if one appears. If the scene stays on **CONNECTING…**, set the permissions yourself: paste `chrome://settings/content/siteDetails?site=https%3A%2F%2Faccautomation.ca` into the address bar (or click the icon at the left of the address bar → **Site settings**) and set **both** of these to **Allow**, then reload the scene:
- **Local network access**
- **Apps on this device** (reaching programs on your own PC — this is the one the bridge needs)

**This is a training tool.** Never connect the bridge to a PLC that controls live machinery or anything that can hurt someone. Use a training PLC, a simulator, or outputs that drive pilot lights only.

---

*ACC Automation — accautomation.ca*  
*YouTube: @ACCautomation*
