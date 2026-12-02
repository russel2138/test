#!/usr/bin/env bash
# Enzonic process supervisor. Keeps console commands available after HERO crashes.
set -Eeuo pipefail
umask 077

REPO="${HERO_REPO_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
if [[ ! -f "$REPO/raven/bootstrap-runtime.sh" && -f "${HOME:-/home/container}/raven/bootstrap-runtime.sh" ]]; then
  REPO="$HOME"
fi
BASE_URL="https://raw.githubusercontent.com/russel2138/test/main"
FILES=(
  enzonic/console.sh
  enzonic/start.sh
  enzonic/resize-window.sh
  enzonic/test.sh
  enzonic/README.md
  raven/bootstrap-runtime.sh
)
APP_PID=""
log() { printf '[hero-console] %s\n' "$*"; }

update_files() {
  local candidate
  git -C "$REPO" fetch --depth=1 origin main || return 1
  candidate="$(git -C "$REPO" rev-parse origin/main)" || return 1
  # Validate all shell files from the fetched revision before replacing the checkout.
  for rel in enzonic/console.sh enzonic/start.sh enzonic/resize-window.sh enzonic/test.sh raven/bootstrap-runtime.sh raven/start-raven.sh; do
    git -C "$REPO" show "$candidate:$rel" | bash -n || return 1
  done
  git -C "$REPO" reset --hard "$candidate" || return 1
  log "Updated runtime from main ($candidate)."
}

show_vnc() {
  local root data port access pass
  root="${ENZONIC_ROOT:-${NRO_ROOT:-${HOME:-$REPO}}}"
  [[ -d "$root" ]] || root="$REPO"
  data="${HERO_DATA_DIR:-$root/hero-data}"
  port="5901"
  access="0"
  if [[ -s "$data/vnc-endpoint.txt" ]]; then
    read -r port access < "$data/vnc-endpoint.txt" || true
  fi
  if [[ "$access" == "1" ]]; then
    log "VNC address: ${HERO_VNC_HOST:-${SERVER_IP:-<Enzonic allocation hostname>}}::$port"
    log 'Direct VNC works only if Enzonic forwards raw TCP on this allocation.'
    log 'Classic VNC password auth does NOT encrypt the connection.'
  else
    log "VNC is currently localhost-only on port $port."
    log 'A usable SERVER_PORT allocation is needed for external VNC.'
  fi
  if [[ -s "$data/runtime/.vnc/passwd" ]]; then
    if [[ -s "$data/vnc-password.txt" ]]; then
      pass=""
      IFS= read -r pass < "$data/vnc-password.txt" || true
      log "VNC password: ${pass:0:8} (only shown on explicit vnc command)"
      unset pass
    elif [[ -n "${VNC_PASSWORD:-}" ]]; then
      log 'VNC password is set in Enzonic Environment as VNC_PASSWORD.'
      log 'Its original plaintext is not stored in hero-data.'
    else
      log 'VNC auth file exists, but plaintext is not available.'
      log 'Check the VNC_PASSWORD secret originally configured in Enzonic.'
    fi
  else
    log 'VNC password has not been initialized yet.'
  fi
}

start_app() {
  if [[ -n "$APP_PID" ]] && kill -0 "$APP_PID" 2>/dev/null; then
    log "HERO already running (runner PID $APP_PID)."
    return
  fi
  if [[ ! -f "$REPO/enzonic/start.sh" ]]; then
    log 'HERO runner missing. Type update to download it.'
    return
  fi
  bash "$REPO/enzonic/start.sh" </dev/null &
  APP_PID=$!
  log "Started runner PID $APP_PID."
}

stop_app() {
  if [[ -n "$APP_PID" ]]; then
    if kill -0 "$APP_PID" 2>/dev/null; then
      kill -TERM "$APP_PID" 2>/dev/null || true
    fi
    wait "$APP_PID" 2>/dev/null || true
    APP_PID=""
  fi
}

reap_app() {
  if [[ -n "$APP_PID" ]] && ! kill -0 "$APP_PID" 2>/dev/null; then
    local result=0
    wait "$APP_PID" 2>/dev/null || result=$?
    log "HERO exited (status $result). Console stays online: update / restart / logs."
    APP_PID=""
  fi
}

shutdown() {
  trap - EXIT INT TERM
  stop_app
}
trap shutdown EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

if [[ "${1:-}" == --check ]]; then
  log "Console script syntax OK. Repository root: $REPO"
  exit 0
fi
[[ "${1:-}" == "" || "${1:-}" == --no-fetch ]] || {
  log 'Usage: bash enzonic/console.sh [--check|--no-fetch]'
  exit 2
}

if [[ "${1:-}" != --no-fetch ]]; then
  log 'Checking GitHub for latest HERO runtime...'
  if ! update_files; then
    log 'Could not refresh code. Existing local files will be used.'
  fi
fi
start_app
log 'Console commands: update | restart | stop | status | logs | vnc | help'
while :; do
  reap_app
  if IFS= read -r -t 2 command_line; then
    # Pterodactyl console input is a line, not a shell command.
    case "$command_line" in
      update)
        log 'Fetching new Enzonic runtime (not GitHub Import/Sync)...'
        if update_files; then
          log 'Update validated. Restarting HERO with the latest code.'
          stop_app
          exec bash "$REPO/raven/start-raven.sh"
        fi
        log 'Update failed; running process and saves were preserved.'
        ;;
      restart|game-restart)
        stop_app
        start_app
        ;;
      exit|shutdown)
        exit 0
        ;;
      start)
        start_app
        ;;
      stop)
        stop_app
        log 'HERO stopped. Console remains active; type restart.'
        ;;
      vnc)
        show_vnc
        ;;
      status)
        if [[ -n "$APP_PID" ]] && kill -0 "$APP_PID" 2>/dev/null; then
          log "Runner active: PID $APP_PID"
        else
          log 'HERO is stopped (or startup failed).'
        fi
        ;;
      logs)
        root="${ENZONIC_ROOT:-${NRO_ROOT:-${HOME:-$REPO}}}"
        data="${HERO_DATA_DIR:-$root/hero-data}"
        if [[ -f "$data/hero.log" ]]; then
          tail -n 45 "$data/hero.log"
        else
          log 'Game log missing; check previous console output.'
        fi
        ;;
      help)
        log 'update: fetch tested code from GitHub and restart game'
        log 'restart: restart game without fetching'
        log 'stop: stop game but keep console alive'
        log 'status: print process state'
        log 'logs: last 45 game log lines'
        log 'vnc: show VNC endpoint and password on demand'
        ;;
      "") ;;
      *) log "Unknown command: $command_line (help for supported commands)" ;;
    esac
  else
    # Avoid busy-looping if the panel disconnects stdin.
    sleep 1
  fi
done
