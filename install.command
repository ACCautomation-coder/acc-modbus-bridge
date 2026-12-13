#!/bin/bash
# ============================================================
#  ACC Automation — Modbus Bridge Installer  v1.0  (macOS)
#  accautomation.ca
#
#  How to run:
#    1. Open Terminal
#    2. Type:  bash /path/to/install.command
#    Or double-click install.command in Finder
# ============================================================

# Allow double-click from Finder — change to script's own directory
cd "$(dirname "$0")"
INSTALLER_DIR="$(pwd)"

# ── Colours ─────────────────────────────────────────────────
RED='\033[0;31m';  GREEN='\033[0;32m'; YELLOW='\033[1;33m'
CYAN='\033[0;36m'; WHITE='\033[1;37m'; DIM='\033[0;37m'
GOLD='\033[0;33m'; BOLD='\033[1m';     NC='\033[0m'

print_header() {
  clear
  echo ""
  echo -e "${GOLD}  ╔══════════════════════════════════════════════╗${NC}"
  echo -e "${YELLOW}  ║   ACC Automation — Modbus Bridge             ║${NC}"
  echo -e "${YELLOW}  ║   Installer  v1.0  (macOS)                   ║${NC}"
  echo -e "${GOLD}  ║   accautomation.ca                           ║${NC}"
  echo -e "${GOLD}  ╚══════════════════════════════════════════════╝${NC}"
  echo ""
}

print_step()    { echo -e "  ${CYAN}[$1/$2]${NC} ${BOLD}$3${NC}"; echo ""; }
print_ok()      { echo -e "  ${GREEN}✔${NC}  $1"; }
print_warn()    { echo -e "  ${YELLOW}⚠${NC}  $1"; }
print_err()     { echo -e "  ${RED}✘${NC}  $1"; }
print_info()    { echo -e "  ${DIM}    $1${NC}"; }
print_divider() { echo -e "  ${DIM}────────────────────────────────────────────${NC}"; }

wait_key() {
  echo ""
  echo -e "  ${DIM}Press any key to continue...${NC}"
  read -rsn1
}

# ── ZIP detection ────────────────────────────────────────────
# When double-clicked inside a zip, Terminal closes the moment
# the script exits — read/pause cannot keep it open.
# Solution: use osascript to show a native macOS dialog box
# which is guaranteed to stay visible until the user clicks OK.
if [[ ! -f "$INSTALLER_DIR/acc-modbus-bridge.js" ]] || \
   [[ ! -f "$INSTALLER_DIR/package.json" ]]; then
  osascript << 'APPLESCRIPT'
display dialog "Please extract the zip file before running the installer.

How to extract:

  1. Close this window
  2. Find the zip file in Finder
  3. Double-click the zip to extract it
  4. Open the extracted folder
  5. Double-click install.command again" \
    with title "ACC Automation — Modbus Bridge Installer" \
    buttons {"OK"} default button "OK" \
    with icon caution
APPLESCRIPT
  exit 0
fi

# ── STEP 1 — Check Node.js ───────────────────────────────────
print_header
print_step 1 5 "Checking for Node.js..."

NODE_VERSION=$(node --version 2>/dev/null)

if [[ -z "$NODE_VERSION" ]]; then
  print_err "Node.js is not installed on this Mac."
  echo ""
  echo -e "  ${WHITE}Node.js is required to run the ACC Modbus Bridge.${NC}"
  echo ""
  echo -e "  ${WHITE}Please download and install the LTS version from:${NC}"
  echo ""
  echo -e "      ${CYAN}https://nodejs.org${NC}"
  echo ""
  echo -e "  ${WHITE}Installation steps:${NC}"
  print_info "1. Visit https://nodejs.org in your browser"
  print_info "2. Click the large LTS button to download the macOS installer"
  print_info "3. Open the downloaded .pkg file and follow the prompts"
  print_info "4. Re-run this installer once Node.js is installed"
  echo ""
  print_divider
  echo ""
  echo -e "  ${DIM}Opening nodejs.org in your browser...${NC}"
  sleep 1
  open "https://nodejs.org"
  wait_key
  exit 1
fi

print_ok "Node.js $NODE_VERSION is installed."
echo ""
sleep 0.8

# ── STEP 2 — Choose install folder ──────────────────────────
print_header
print_step 2 5 "Choose install folder"

DEFAULT_FOLDER="$HOME/ACC/modbus-bridge"

echo -e "  ${WHITE}Where would you like to install the Modbus Bridge?${NC}"
echo ""
print_info "Default location:  $DEFAULT_FOLDER"
echo ""
echo -e "  ${DIM}Press Enter to accept the default, or type a new path:${NC}"
echo -ne "  ${YELLOW}> ${NC}"
read USER_FOLDER

if [[ -z "$USER_FOLDER" ]]; then
  INSTALL_FOLDER="$DEFAULT_FOLDER"
else
  # Expand ~ if the user typed it
  INSTALL_FOLDER="${USER_FOLDER/#\~/$HOME}"
fi

echo ""
print_info "Install folder:  $INSTALL_FOLDER"
echo ""

if [[ ! -d "$INSTALL_FOLDER" ]]; then
  if mkdir -p "$INSTALL_FOLDER" 2>/dev/null; then
    print_ok "Folder created."
  else
    print_err "Could not create folder: $INSTALL_FOLDER"
    print_info "Please check the path and try again."
    wait_key
    exit 1
  fi
else
  print_ok "Folder already exists — will install into it."
fi

sleep 0.6

# ── STEP 3 — Copy files ──────────────────────────────────────
print_header
print_step 3 5 "Copying files..."

ALL_COPIED=true
for FILE in "acc-modbus-bridge.js" "package.json"; do
  SRC="$INSTALLER_DIR/$FILE"
  DST="$INSTALL_FOLDER/$FILE"
  if [[ -f "$SRC" ]]; then
    if cp "$SRC" "$DST" 2>/dev/null; then
      print_ok "Copied:  $FILE"
    else
      print_err "Failed to copy: $FILE"
      ALL_COPIED=false
    fi
  else
    print_warn "Not found in installer folder: $FILE"
    ALL_COPIED=false
  fi
done

if [[ "$ALL_COPIED" == false ]]; then
  echo ""
  print_err "Some files could not be copied. Please check the above and try again."
  wait_key
  exit 1
fi

echo ""
sleep 0.6

# ── STEP 4 — npm install ─────────────────────────────────────
print_header
print_step 4 5 "Installing Node.js packages (ws, serialport)..."
print_info "This may take 30–60 seconds on first install..."
echo ""

cd "$INSTALL_FOLDER"
npm install 2>&1
NPM_EXIT=$?
cd "$INSTALLER_DIR"

if [[ $NPM_EXIT -eq 0 ]]; then
  print_ok "Packages installed successfully."
else
  print_warn "npm install reported warnings — this is usually OK."
fi

echo ""
sleep 0.6

# ── STEP 5 — Configure startup script ───────────────────────
print_header
print_step 5 5 "Create startup shortcut"

echo -e "  ${WHITE}How will you be connecting your Modbus master?${NC}"
echo ""
echo -e "    ${CYAN}[1]${NC}  Ethernet only   (Modbus TCP)"
echo -e "    ${CYAN}[2]${NC}  Serial only     (Modbus RTU via RS-485 / RS-232)"
echo -e "    ${CYAN}[3]${NC}  Both            (Modbus TCP + RTU simultaneously)"
echo ""
echo -ne "  ${DIM}Enter 1, 2, or 3: ${NC}"
read MODE_CHOICE

# ── TCP port ─────────────────────────────────────────────────
TCP_PORT="5020"
if [[ "$MODE_CHOICE" == "1" || "$MODE_CHOICE" == "3" ]]; then
  echo ""
  echo -e "  ${WHITE}Modbus TCP port  (press Enter for default 5020):${NC}"
  print_info "Use 502 for the standard Modbus port (requires sudo)."
  echo -ne "  ${YELLOW}> ${NC}"
  read PORT_INPUT
  if [[ -n "$PORT_INPUT" ]]; then
    TCP_PORT="$PORT_INPUT"
  fi
fi

# ── Serial settings ──────────────────────────────────────────
SERIAL_PORT="/dev/tty.usbserial-0001"
BAUD_RATE="9600"
PARITY="none"

if [[ "$MODE_CHOICE" == "2" || "$MODE_CHOICE" == "3" ]]; then
  echo ""

  # List available serial ports
  PORTS=$(ls /dev/tty.usb* /dev/tty.serial* 2>/dev/null)
  if [[ -n "$PORTS" ]]; then
    echo -e "  ${WHITE}Available serial ports on this Mac:${NC}"
    while IFS= read -r P; do
      print_info "$P"
    done <<< "$PORTS"
  else
    print_warn "No USB serial ports detected. Make sure your adapter is plugged in."
  fi

  echo ""
  echo -e "  ${WHITE}Serial port  (press Enter for default $SERIAL_PORT):${NC}"
  echo -ne "  ${YELLOW}> ${NC}"
  read PORT_INPUT
  if [[ -n "$PORT_INPUT" ]]; then SERIAL_PORT="$PORT_INPUT"; fi

  echo ""
  echo -e "  ${WHITE}Baud rate  (press Enter for default 9600):${NC}"
  print_info "Common rates: 9600  19200  38400  57600  115200"
  echo -ne "  ${YELLOW}> ${NC}"
  read BAUD_INPUT
  if [[ -n "$BAUD_INPUT" ]]; then BAUD_RATE="$BAUD_INPUT"; fi

  echo ""
  echo -e "  ${WHITE}Parity  (press Enter for default none):${NC}"
  print_info "Options: none  even  odd"
  echo -ne "  ${YELLOW}> ${NC}"
  read PARITY_INPUT
  if [[ -n "$PARITY_INPUT" ]]; then PARITY="$PARITY_INPUT"; fi
fi

# ── Helper: write a startup .command file ────────────────────
write_start_command() {
  local path="$1" label="$2" cmd="$3"
  cat > "$path" << STARTSCRIPT
#!/bin/bash
# ============================================================
#  ACC Automation — Modbus Bridge  ($label)
#  accautomation.ca
#
#  Double-click this file to start the bridge.
#  Keep this window open while using Modbus.
#  Close the window to stop the bridge.
# ============================================================
cd "\$(dirname "\$0")"
echo ""
echo " Starting ACC Modbus Bridge ($label)..."
echo " Keep this window open while using Modbus."
echo ""
$cmd
echo ""
echo " Bridge stopped. Press any key to close..."
read -rsn1
STARTSCRIPT
  chmod +x "$path"
}

# ── Build node commands ───────────────────────────────────────
NODE_CMD_TCP="node acc-modbus-bridge.js --mode tcp --modbus-port $TCP_PORT"
NODE_CMD_RTU="node acc-modbus-bridge.js --mode rtu --serial-port $SERIAL_PORT --baud $BAUD_RATE --parity $PARITY"
NODE_CMD_DEF="node acc-modbus-bridge.js --mode tcp --modbus-port 5020"

# ── Write startup file(s) ─────────────────────────────────────
if [[ "$MODE_CHOICE" == "3" ]]; then
  echo ""
  print_warn "Both TCP and RTU selected."
  print_info "Two startup files will be created  -  only one should run at a time."
  echo ""
  START_SCRIPT_TCP="$INSTALL_FOLDER/start-modbus-bridge-tcp.command"
  START_SCRIPT_RTU="$INSTALL_FOLDER/start-modbus-bridge-rtu.command"
  write_start_command "$START_SCRIPT_TCP" "Ethernet TCP" "$NODE_CMD_TCP"
  write_start_command "$START_SCRIPT_RTU" "Serial RTU"   "$NODE_CMD_RTU"
  print_ok "Created:  start-modbus-bridge-tcp.command  (Ethernet / Modbus TCP)"
  print_ok "Created:  start-modbus-bridge-rtu.command  (Serial / Modbus RTU)"
  START_SCRIPT="$START_SCRIPT_TCP"   # default for alias below
else
  case "$MODE_CHOICE" in
    1) NODE_CMD="$NODE_CMD_TCP"; LABEL="Ethernet TCP" ;;
    2) NODE_CMD="$NODE_CMD_RTU"; LABEL="Serial RTU"   ;;
    *) print_warn "Invalid choice  -  defaulting to TCP mode on port 5020."
       NODE_CMD="$NODE_CMD_DEF"; LABEL="Ethernet TCP" ;;
  esac
  START_SCRIPT="$INSTALL_FOLDER/start-modbus-bridge.command"
  write_start_command "$START_SCRIPT" "$LABEL" "$NODE_CMD"
  print_ok "Created:  start-modbus-bridge.command"
fi

# ── Optional Applications alias ──────────────────────────────
echo ""
if [[ "$MODE_CHOICE" == "3" ]]; then
  echo -ne "  ${WHITE}Would you like aliases in your Applications folder for both? [y/N]: ${NC}"
else
  echo -ne "  ${WHITE}Would you like an alias in your Applications folder? [y/N]: ${NC}"
fi
read ALIAS_CHOICE

if [[ "$ALIAS_CHOICE" =~ ^[Yy] ]]; then
  # Create ~/Applications if it doesn't exist
  mkdir -p "$HOME/Applications" 2>/dev/null
  if [[ "$MODE_CHOICE" == "3" ]]; then
    ln -sf "$START_SCRIPT_TCP" "$HOME/Applications/ACC Modbus Bridge (TCP).command" 2>/dev/null &&       print_ok "Alias created:  ACC Modbus Bridge (TCP).command"
    ln -sf "$START_SCRIPT_RTU" "$HOME/Applications/ACC Modbus Bridge (RTU).command" 2>/dev/null &&       print_ok "Alias created:  ACC Modbus Bridge (RTU).command"
  else
    ln -sf "$START_SCRIPT" "$HOME/Applications/ACC Modbus Bridge.command" 2>/dev/null &&       print_ok "Alias created in ~/Applications" ||       print_warn "Could not create alias  -  you can still launch from the install folder."
  fi
fi

# ── macOS Gatekeeper note ────────────────────────────────────
echo ""
print_divider
echo ""
echo -e "  ${YELLOW}macOS Security Note:${NC}"
echo ""
print_info "macOS may show a security warning the first time you run any"
print_info ".command file from this installer (including install.command"
print_info "itself and start-modbus-bridge.command)."
echo ""
print_info "To allow it:"
print_info "  • Right-click (or Control-click) the .command file"
print_info "  • Select  Open"
print_info "  • Click  Open  in the dialog that appears"
print_info "  • You only need to do this once per file."
echo ""
print_divider

# ── Done ─────────────────────────────────────────────────────
echo ""
print_header
echo -e "  ${GREEN}${BOLD}✔  Installation complete!${NC}"
echo ""
print_divider
echo ""
echo -e "  ${WHITE}Install folder:${NC}"
print_info "$INSTALL_FOLDER"
echo ""
echo -e "  ${WHITE}To start the Modbus Bridge:${NC}"
if [[ "$MODE_CHOICE" == "3" ]]; then
  print_info "Ethernet TCP  ->  start-modbus-bridge-tcp.command"
  print_info "Serial RTU    ->  start-modbus-bridge-rtu.command"
  echo ""
  print_warn "Run only ONE at a time with the ACC scenes."
else
  print_info "Double-click  start-modbus-bridge.command  in the install folder"
fi
echo ""
print_divider
echo ""
echo -e "  ${WHITE}Then open any ACC scene in your browser and${NC}"
echo -e "  ${WHITE}click the  ⬡ MODBUS  button to connect.${NC}"
echo ""
echo -e "  ${GOLD}More tutorials at  accautomation.ca${NC}"
echo ""
print_divider
echo ""
echo -ne "  ${WHITE}Would you like to start the bridge now? [y/N]: ${NC}"
read START_NOW

if [[ "$START_NOW" =~ ^[Yy] ]]; then
  open "$START_SCRIPT"
fi

echo ""
wait_key
