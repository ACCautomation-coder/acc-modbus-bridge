# Changelog

## 3.1.0 — 2026-12-13
- **Security:** the WebSocket server now listens on 127.0.0.1 (this PC only) by default. Use `--ws-host 0.0.0.0` to open it to the network.
- **Security:** browser connections are accepted only from https://accautomation.ca, https://www.accautomation.ca and localhost pages. Add others with `--allow-origin` (`null` for pages opened from a local file). Refused connections are logged with the option that would allow them.
- Startup banner shows the real WebSocket address; Modbus TCP line alignment fixed.
- `--list-ports` now reports the real error when listing fails, instead of always saying serialport is not installed.
- Version numbers unified (code said 3.0, package.json said 2.0.0). Banner lines aligned.
- The old copy of the control panel scene was removed from the package; use the scenes at https://accautomation.ca/simulator/.
- Modbus TCP and RTU behaviour is unchanged.
- Modbus writes are logged only when they change a value (`--verbose` logs every write). A PLC polling every 100 ms no longer floods the window.
- README: who controls the outputs (scene RUN vs Modbus master), matching the 2026-12-13 scene versions.
- README: how to allow the two Chrome/Edge permissions (Local network access, Apps on this device) a scene needs to reach the bridge.

## 3.0 — 2026-04-06
- Windows (install.bat) and macOS (install.command) installers. Modbus TCP and RTU (or both at once, sharing one data image), multiple ACC Modbus Poll clients, function codes 01 02 03 04 05 06 15 16.
