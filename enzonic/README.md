# HERO Emulator V2 on Enzonic Generic Java

Experimental Enzonic target derived from Botkeep. No changes to Botkeep or Altare.

## Setup

1. Select a Linux x86_64 Generic Java runtime (Java 17+ recommended).
2. Import `russel2138/test`, branch `enzonic/hero-v2`, repository root.
3. Upload your original `HERO-Emulator-V2.jar` into the server HOME (or upload `HERO-Emulator-V2.zip`).
4. Set the Startup command to:

```bash
bash enzonic/console.sh
```

If Git import is unavailable but a custom shell startup is supported, bootstrap once:

```bash
bash -lc 'u=https://raw.githubusercontent.com/russel2138/test/enzonic/hero-v2/enzonic/console.sh; if command -v curl >/dev/null 2>&1; then curl -fsSL "$u" -o /tmp/enzonic-console.sh; else wget -qO /tmp/enzonic-console.sh "$u"; fi && exec bash /tmp/enzonic-console.sh'
```

If the panel only accepts a fixed java -jar command, a dedicated Java entrypoint is still required; this shell startup cannot be pasted into a JAR filename field.

## Configuration

- Default VNC display: 1280x800, 16-bit color. The helper attempts to enlarge the HERO window to fill the display using rootless xdotool. If unavailable, resize manually; game startup continues.
- Java heap: 32–256 MiB by default, configurable via HERO_XMS_MB and HERO_XMX_MB.
- HERO_GEOMETRY=1280x800, HERO_RESIZE=1 (set 0 to disable window resizing).
- VNC uses the assigned SERVER_PORT when available. Set HERO_VNC_HOST to the external hostname shown in the panel, not an internal address. Use HERO_VNC_PUBLIC=0 for localhost-only mode.
- VNC_PASSWORD: optional secret (classic VNC uses only the first eight characters). Otherwise generated locally and shown by the explicit vnc command.
- Raw TCP forwarding is required for a native VNC viewer. HTTP-only routing is insufficient. Use an approved encrypted transport if available; classic VNC is not encrypted.
- No desktop environment, no extra MicroEmulator, no watchdog or automatic crash restart.
- Data and logs live in hero-data/ under HOME; back up this folder before reinstalling.

## Console

`update`, `restart`, `stop`, `status`, `logs`, `vnc`, `help`.

The supervisor fetches the Enzonic branch at startup and validates downloaded scripts before replacing them. The update command restarts HERO while retaining saved data.

## Validation

```bash
bash enzonic/test.sh
bash enzonic/start.sh --check
```

Not live-tested on Enzonic. Requires Bash, curl/wget, compatible Debian/Ubuntu package tooling for the portable TigerVNC bootstrap, and an allocated TCP port for direct VNC access. The shell smoke tests do not prove game startup or window resize on the hosting platform.
