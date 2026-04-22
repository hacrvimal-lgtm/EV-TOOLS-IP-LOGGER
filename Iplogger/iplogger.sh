#!/bin/bash

# ==========================================
# EV CYBER ACADEMY – IP LOGGER PRO (PRO UI)
# ==========================================

OLD_TOR_IP=""
ROTATION_INTERVAL=30
MAX_RETRIES=5
RETRY_DELAY=5
LOG_FILE="$HOME/ev_ip_logger.log"

# Colors
RED="\e[1;31m"
GREEN="\e[1;32m"
YELLOW="\e[1;33m"
BLUE="\e[1;34m"
CYAN="\e[1;36m"
MAGENTA="\e[1;35m"
RESET="\e[0m"

# -------------------------------
# UI HELPERS
# -------------------------------

banner() {
  clear
  echo -e "${BLUE}"
  echo " ███████╗██╗   ██╗      "
  echo " ██╔════╝██║   ██║   "
  echo " █████╗  ██║   ██║    "
  echo " ██╔══╝  ╚██╗ ██╔╝   "
  echo " ███████╗ ╚████╔╝    "
  echo " ╚══════╝  ╚═══╝              Buily By : vimalthehacker "
  echo -e "${GREEN}        EV CYBER ACADEMY - IP LOGGER PRO${RESET}"
  echo -e "${BLUE}============================================================${RESET}"
}

step() {
  echo -e "${CYAN}[STEP]${RESET} $1"
}

info() {
  echo -e "${BLUE}[INFO]${RESET} $1"
}

success() {
  echo -e "${GREEN}[SUCCESS]${RESET} $1"
}

warn() {
  echo -e "${YELLOW}[WARN]${RESET} $1"
}

error() {
  echo -e "${RED}[ERROR]${RESET} $1"
}

# -------------------------------
# DEPENDENCY CHECK
# -------------------------------

banner
step "Checking required dependencies..."

for pkg in tor curl nc; do
  if ! command -v $pkg &> /dev/null; then
    warn "$pkg not found. Installing..."
    apt-get install -y $pkg
  else
    success "$pkg is available"
  fi
done

# -------------------------------
# TOR SETUP
# -------------------------------

step "Starting Tor service..."
systemctl start tor
systemctl enable tor

step "Verifying Tor ControlPort..."
if ! grep -q "ControlPort 9051" /etc/tor/torrc; then
  warn "ControlPort not found. Adding..."
  echo "ControlPort 9051" >> /etc/tor/torrc
  systemctl restart tor
  success "ControlPort enabled"
else
  success "ControlPort already configured"
fi

# -------------------------------
# CORE FUNCTIONS
# -------------------------------

get_real_ip() {
  curl -s --max-time 8 https://ifconfig.me
}

get_tor_ip() {
  curl -s --socks5 127.0.0.1:9050 --max-time 8 https://ifconfig.me
}

rotate_ip() {
  step "Requesting new Tor circuit (NEWNYM)..."
  echo -e "authenticate ''\nsignal NEWNYM\nquit" | nc 127.0.0.1 9051
  sleep 5
}

verify_ip_change() {
  local retries=0

  step "Verifying IP change..."

  while [[ $retries -lt $MAX_RETRIES ]]; do
    NEW_TOR_IP=$(get_tor_ip)

    if [[ -n "$NEW_TOR_IP" && "$NEW_TOR_IP" != "$OLD_TOR_IP" ]]; then
      success "New Tor IP: $NEW_TOR_IP"
      info "Time: $(date)"

      log_ip_change "SUCCESS"
      OLD_TOR_IP=$NEW_TOR_IP
      return 0
    fi

    warn "IP not changed yet... retry $((retries+1))/$MAX_RETRIES"
    sleep $RETRY_DELAY
    ((retries++))
  done

  error "IP rotation failed after retries"
  log_ip_change "FAILED"
  return 1
}

handle_ip_rotation() {
  rotate_ip
  verify_ip_change
}

log_ip_change() {
  local status="$1"
  local timestamp=$(date "+%Y-%m-%d %H:%M:%S")
  echo "$timestamp | OLD: $OLD_TOR_IP | NEW: $NEW_TOR_IP | $status" >> "$LOG_FILE"
}

teaching_mode() {
  banner
  step "Analyzing network layers..."

  echo ""
  info "Local IP : $(ifconfig | grep 'inet ' | awk '{print $2}' | head -n 1)"
  info "Real IP  : $(get_real_ip)"
  info "Tor IP   : $(get_tor_ip)"
  echo ""

  echo -e "${MAGENTA}Explanation:${RESET}"
  echo "ifconfig → Local network IP"
  echo "curl     → ISP public IP"
  echo "Tor      → Masked external IP"

  read -p "Press Enter..."
}

auto_rotate() {
  banner
  step "Starting Auto Rotation Mode (30 sec interval)"

  OLD_TOR_IP=$(get_tor_ip)
  success "Initial Tor IP: $OLD_TOR_IP"
  echo ""

  while true; do
    handle_ip_rotation
    info "Next rotation in $ROTATION_INTERVAL seconds..."
    sleep $ROTATION_INTERVAL
    echo ""
  done
}

# -------------------------------
# MAIN MENU
# -------------------------------

while true; do
  banner

  echo -e "${CYAN}1.${RESET} Rotate IP Once"
  echo -e "${CYAN}2.${RESET} Show Current IP"
  echo -e "${CYAN}3.${RESET} Teaching Mode"
  echo -e "${CYAN}4.${RESET} Restart Tor"
  echo -e "${CYAN}5.${RESET} Auto Rotation (30 sec)"
  echo -e "${CYAN}6.${RESET} Exit"

  echo ""
  echo -ne "${YELLOW}Choose option ➤ ${RESET}"
  read option

  case $option in
    1)
      banner
      OLD_TOR_IP=$(get_tor_ip)
      handle_ip_rotation
      ;;
    2)
      banner
      step "Fetching IP details..."
      echo ""
      info "REAL IP: $(get_real_ip)"
      info "TOR  IP: $(get_tor_ip)"
      ;;
    3)
      teaching_mode
      ;;
    4)
      banner
      step "Restarting Tor service..."
      systemctl restart tor
      OLD_TOR_IP=$(get_tor_ip)
      success "Tor restarted"
      ;;
    5)
      auto_rotate
      ;;
    6)
      echo -e "${RED}Exiting...${RESET}"
      exit 0
      ;;
    *)
      error "Invalid option"
      ;;
  esac

  echo ""
  read -p "Press Enter to continue..."
done
