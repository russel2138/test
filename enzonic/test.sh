#!/usr/bin/env bash
set -euo pipefail
dir="$(cd "$(dirname "$0")/.." && pwd)"
for script in "$dir/enzonic/"*.sh "$dir/raven/bootstrap-runtime.sh"; do bash -n "$script"; done
bash "$dir/enzonic/console.sh" --check
# Smoke tests must not inherit panel-specific runtime configuration.
unset HERO_XMS_MB HERO_XMX_MB HERO_GEOMETRY HERO_DISPLAY HERO_VNC_PUBLIC HERO_VNC_PORT SERVER_PORT
for opt in HERO_XMX_MB=bad HERO_XMS_MB=900 HERO_GEOMETRY=bad HERO_VNC_PUBLIC=bad HERO_VNC_PUBLIC=1; do
  if env "$opt" bash "$dir/enzonic/start.sh" --check >/dev/null 2>&1; then echo "Invalid config passed: $opt" >&2; exit 1; fi
done
output="$(bash "$dir/enzonic/start.sh" --check)"
[[ "$output" == *"heap=32m..256m"* && "$output" == *"display=1280x800"* && "$output" == *"port=5901, public=0"* ]]
output="$(env SERVER_PORT=53360 bash "$dir/enzonic/start.sh" --check)"
[[ "$output" == *"port=53360, public=1"* ]]
output="$(env SERVER_PORT=53360 HERO_VNC_PUBLIC=0 bash "$dir/enzonic/start.sh" --check)"
[[ "$output" == *"port=5901, public=0"* ]]
grep -Fq 'enzonic/resize-window.sh' "$dir/enzonic/start.sh"
grep -Fq 'enzonic/hero-v2' "$dir/enzonic/console.sh"
echo "Enzonic HERO smoke checks passed"
