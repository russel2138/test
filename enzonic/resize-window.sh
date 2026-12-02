#!/usr/bin/env bash
# Resize the HERO X11 window without a desktop environment or root.
set -euo pipefail
pid="$1"; geometry="$2"; runtime="$3"
width="${geometry%x*}"; height="${geometry#*x}"
tool="$(command -v xdotool || true)"
localroot="$runtime/xdotool"
vnc="$runtime/vnc"
export LD_LIBRARY_PATH="$localroot/usr/lib/x86_64-linux-gnu:$vnc/usr/lib/x86_64-linux-gnu:$vnc/lib/x86_64-linux-gnu:$vnc/usr/lib:${LD_LIBRARY_PATH:-}"
if [[ -z "$tool" ]]; then
  tool="$localroot/usr/bin/xdotool"
  if [[ ! -x "$tool" ]] || ! "$tool" --version >/dev/null 2>&1; then
    if ! command -v apt-get >/dev/null || ! command -v dpkg-deb >/dev/null; then
      echo "[resize] xdotool unavailable; resize HERO manually. Display remains wide."; exit 0
    fi
    aptroot="$runtime/.raven-apt"
    mkdir -p "$aptroot/state/lists/partial" "$aptroot/cache/archives/partial" "$aptroot/log" "$localroot"
    opts=(-o "Dir::State=$aptroot/state" -o "Dir::State::status=/var/lib/dpkg/status" -o "Dir::Cache=$aptroot/cache" -o "Dir::Log=$aptroot/log" -o Debug::NoLocking=1 -o APT::Sandbox::User= -o Acquire::Retries=2)
    if [[ -s "$aptroot/sources.list" ]]; then opts+=(-o "Dir::Etc::sourcelist=$aptroot/sources.list" -o Dir::Etc::sourceparts=-); fi
    stage="$(mktemp -d "$runtime/.resize.XXXXXXXX")"
    trap 'rm -rf "$stage"' EXIT
    if ! (cd "$stage" && apt-get "${opts[@]}" download xdotool libxdo3); then
      if ! apt-get "${opts[@]}" update || ! (cd "$stage" && apt-get "${opts[@]}" download xdotool libxdo3); then
        echo "[resize] rootless xdotool download failed; resize HERO manually."; exit 0
      fi
    fi
    for deb in "$stage/"*.deb; do dpkg-deb -x "$deb" "$localroot"; done
  fi
fi
if ! "$tool" --version >/dev/null 2>&1; then echo "[resize] xdotool dependencies unavailable; resize manually."; exit 0; fi
last=""
# Search only HERO windows, choose the largest visible candidate, and handle a replaced splash window.
for ((i=0; i<30; i++)); do
  kill -0 "$pid" 2>/dev/null || exit 0
  candidates="$("$tool" search --onlyvisible --pid "$pid" 2>/dev/null || true)"
  if [[ -z "$candidates" ]]; then candidates="$("$tool" search --onlyvisible --name HERO 2>/dev/null || true)"; fi
  best=""; area=0
  while IFS= read -r win; do
    [[ "$win" =~ ^[0-9]+$ ]] || continue
    dimensions="$("$tool" getwindowgeometry --shell "$win" 2>/dev/null | awk -F= '$1=="WIDTH"{w=$2} $1=="HEIGHT"{h=$2} END{print w+0,h+0}' || true)"
    read -r w h <<< "$dimensions"
    [[ "$w" =~ ^[0-9]+$ && "$h" =~ ^[0-9]+$ ]] || continue
    if ((w>=200 && h>=150 && w*h>area)); then best="$win"; area=$((w*h)); fi
  done <<< "$candidates"
  if [[ -n "$best" && "$best" != "$last" ]]; then
    if "$tool" windowmove "$best" 0 0 && "$tool" windowsize "$best" "$width" "$height"; then
      echo "[resize] HERO window expanded to $geometry (window $best)"; last="$best"
    fi
  fi
  sleep 2
done
if [[ -z "$last" ]]; then echo "[resize] No visible HERO window found within 60 seconds; resize manually."; fi
