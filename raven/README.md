# RavenHost / Pterodactyl Java runtime

Thư mục này là runtime cho RavenHost và các host Pterodactyl Java tương thích.

## Launcher

File dùng chung:

```text
ptero-launcher.jar
```

Launcher tương thích Java 8+, tự clone/pull:

```text
https://github.com/russel2138/test.git
```

vào:

```text
/home/container/.nro-raven-src
```

rồi chạy:

```text
raven/start-raven.sh
```

Tên JAR trên từng host có thể khác nhau:

```text
RavenHost:  sneakyhub.jar   (nếu egg đang cố định tên này)
Zampto:     server.jar      (Minecraft Java Generic)
```

Chỉ cần đổi tên cùng một `ptero-launcher.jar`; không cần fork runtime riêng cho từng host.

## Persistent files

Game mặc định:

```text
/home/container/game.jar
```

Game bổ sung:

```text
/home/container/games/*.jar
```

Emulator bổ sung:

```text
/home/container/emulators/*.jar
```

State:

```text
/home/container/nro-data/
```

Không xóa `nro-data/` khi update launcher hoặc scripts.

## Runtime selection

Uploaded emulator JAR phải tương thích MicroEmulator (`org.microemu.app.Main`). MIDlet class được đọc tự động từ `META-INF/MANIFEST.MF`.

Mỗi cặp game/emulator riêng có state riêng:

```text
/home/container/nro-data/profiles/<game>/<emulator>/.microemulator/
```

Selection hiện tại:

```text
/home/container/nro-data/current-selection.env
```

## Panel console commands

Panel console là stdin của runtime, **không phải shell**.

```text
list
status
restart MICRO_NST AUTO50_X1
restart
start
stop
game-restart
loop-check
log
log-stop
vnc
help
```

`restart <emulator> <game>` đổi runtime và ghi nhớ selection.

`stop` tạm dừng stack cho tới `start`, `restart`, hoặc full server restart.


## Per-host RMS storage mode (Zampto)

By default, MicroEmulator uses persistent file-backed RMS on every host.
Switch **only the Zampto server** to memory-backed RMS using its panel console:

```text
update
rms-mode memory
game-restart
status
```

`rms-mode` displays the currently configured mode.
`rms-mode file` restores file-backed RMS; restart the game afterward.

- The mode persists per **container** at `/home/container/nro-data/rms-mode.conf`.
- In `memory` mode, RecordStore is supported but loses all contents on game restart.
- Existing on-disk RMS data is **not deleted**, and will be reused if switched back to `file`.
- Switching the mode requires `game-restart` or `restart` to take effect.
- This does not change RMS mode on RavenHost, Enzonic, or other containers sharing the repo.

## Java 17 game runtime

RavenHost có thể vẫn dùng image Java 8 để khởi động `ptero-launcher.jar`. Runtime tự tải Eclipse Temurin JRE 17 portable vào:

```text
/home/container/nro-data/java17/
```

MicroEmulator/game luôn được chạy bằng:

```text
/home/container/nro-data/java17/bin/java
```

Không cần panel hỗ trợ đổi Docker image sang Java 17.

## Optional SOCKS5 proxy (game JVM only)

The proxy is selected per command. Omitting the proxy always starts the game with a **direct connection**; the proxy is **not** written to the saved emulator/game selection.

```text
restart                                    # direct, reuse chosen emulator/game
restart MICRO_NST V9_X1.jar                 # direct, choose emulator/game
restart 1.2.3.4:1080                       # SOCKS5 without authentication
restart 1.2.3.4:1080:user:password         # SOCKS5 with authentication
restart MICRO_NST V9_X1.jar 1.2.3.4:1080
restart MICRO_NST V9_X1.jar 1.2.3.4:1080:user:password
game-restart 1.2.3.4:1080:user:password     # restart just the game
```

`start` accepts the same optional arguments, but if a game is already running, use `restart` or `game-restart` to apply changes. Format is `ip:port` or `ip:port:user:password`; domain names are accepted as hostnames. IPv6 addresses, colons within credentials, and spaces in credentials are not supported by this command parser.

A SOCKS5 endpoint without credentials sets only JVM SOCKS settings. A SOCKS5 endpoint with credentials additionally starts the `Socks5AuthAgent`, which registers a JVM `Authenticator`. The agent source is `Socks5AuthAgent.java` and the Java 8-compatible agent payload is `socks5-auth-agent.jar.b64`. The script decodes and SHA-256 verifies it into `/home/container/nro-data/socks5-auth-agent.jar` on first authenticated use; no JDK is needed on the host.

Credentials are passed to the **game JVM** through environment variables rather than JVM `-D` arguments, but the proxy value still appears in the Pterodactyl console input/history, and users who can inspect process environments may read credentials. Do not commit real passwords into the repository.

Only Java sockets respecting JVM SOCKS proxy settings are redirected. This is not a container-wide proxy and does not affect the launcher or VNC. Verify real game connections before relying on the proxy.


## Enzonic: resize from the server Console (no Startup Command editing)

The Raven-based runtime supports a persistent per-server resolution setting.

In the **Enzonic Console** (commands, not an SSH shell):

```text
update
resolution wide
restart
```

- `update` reloads the Raven runtime from GitHub.
- `resolution wide` saves VNC 1280x800 and MicroEmulator device 1100x680 under `nro-data/display-size.conf`.
- `restart` recreates VNC and the game using that setting. Reconnect the VNC viewer when the session restarts.
- `start` and future `restart` commands continue using the saved screen size, including after full server restarts.
- `resolution` shows the selected size. `resolution normal` restores 640x480 / 320x240, and `resolution 1024x768` selects a custom desktop size.

This does **not** modify the HERO V2 JAR or other hosts. Some mobile game clients may not scale their internal graphics even if the MicroEmulator device becomes larger. If Enzonic is using a different launcher than Raven, these console commands will not appear; confirm its startup runtime first.

## Enzonic: standalone HERO Emulator V2 using the existing launcher

Keep the current ptero-launcher.jar and Startup settings. Upload your original HERO-Emulator-V2.jar to the server root (next to ptero-launcher.jar and game.jar), then type `update` in the existing Raven console. The main branch now detects that exact root filename and switches to the standalone HERO console automatically. No branch import or startup change is required. The HERO display defaults to 1280x800 and the window resize helper attempts to fill it. Existing nro-data and game.jar are preserved; HERO writes separately to hero-data. Other deployments without the root HERO JAR keep their previous runtime.

Use `vnc`, `status`, `restart`, `stop`, `start`, `logs`, and `update` in the new console. Remove or move the root HERO JAR and run `update` (or restart the hosting server) to return to the original Raven runtime. Direct VNC requires the host's allocated TCP port. Actual Enzonic startup and resize remain unverified.
