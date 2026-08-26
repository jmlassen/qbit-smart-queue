# qBit Smart Queue

A lightweight Windows helper for qBittorrent that keeps a one-at-a-time download queue moving.

When the active torrent stays below a configurable speed for long enough, qBit Smart Queue moves it to the bottom and lets the next queued torrent try. It never deletes the torrent or its data.

## How it works

![qBit Smart Queue workflow](qbit-smart-queue-demo.png)

## Why

qBittorrent's built-in **Do not count slow torrents in these limits** can cause several slow torrents to run at the same time. qBit Smart Queue instead keeps **one active download** and rotates genuinely slow/stalled torrents out of the way.

## Features

- Below-speed timeout, default **500 KiB/s for 3 minutes**
- Detects magnets stuck on **Downloading metadata (`metaDL`)** and rotates them after a separate timeout
- Handles `downloading`, `stalledDL` and `metaDL`
- Sends slow torrent to the bottom of the queue
- 30-minute cooldown / short retry grace for repeatedly bad torrents
- Single-instance protection
- Hidden Windows startup
- No administrator rights required
- Daily logs and `status.json`
- Dry-run mode
- Ignores Force Start torrents
- Optional qBittorrent 5.2+ API-key authentication
- No passwords/API keys stored in the repo
- Optional web dashboard showing live status and logs (port 8090)
- Optional Docker deployment

# Installation — easiest method

## 1. qBittorrent settings

Open:

**Tools → Options → BitTorrent**

Set:

- **Maximum active downloads:** `1`
- **Do not count slow torrents in these limits:** OFF

Do not use **Force Start** on torrents you want qBit Smart Queue to manage.

Then open:

**Tools → Options → Web UI**

- Enable **Web User Interface**
- Note the Web UI port (commonly `8080`)
- For a local-only setup, enable **Bypass authentication for clients on localhost**
- Click **Apply**

You do **not** need to expose the Web UI to the internet.

## 2. Download and extract the release ZIP

Extract the ZIP to any folder.

## 3. Run `install.cmd`

Double-click:

```text
install.cmd
```

That's the recommended install method.

`install.cmd` deliberately launches PowerShell with `-ExecutionPolicy Bypass`, so Windows systems that require signed `.ps1` files do not hit the common **"script is not digitally signed"** error.

The installer asks for the qBittorrent Web UI URL:

```text
http://127.0.0.1:8080
```

If your qBittorrent uses another port, for example `8081`, enter:

```text
http://127.0.0.1:8081
```

The installer tests the API and explains what to change if it receives `403 Forbidden`.

After installation, qBit Smart Queue:

- lives in `%LOCALAPPDATA%\qBitSmartQueue`
- starts hidden
- starts automatically when you sign in to Windows
- requires no Administrator privileges

# Manual installation

If you prefer a terminal, use this instead of running `install.ps1` directly:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\install.ps1" -StartNow
```

Do **not** use plain:

```powershell
.\install.ps1
```

on machines with an `AllSigned` execution policy, because Windows will reject the unsigned script.

# Docker

qBit Smart Queue can also run as a container instead of a Windows Startup process. This is useful on a NAS, server, or any host where you'd rather manage it with `docker compose`.

```powershell
docker compose up -d --build
```

This builds the image from the included `Dockerfile`, mounts the repo into the container so `config.json`, logs, `status.json` and retry state persist across restarts, and starts:

- `qbit-smart-queue.ps1` (the queue manager)
- `web-server.ps1` (the dashboard, listening on port `8090`)

Before starting the container:

- Copy `config.example.json` to `config.json` and set `QbitUrl`.
- If qBittorrent runs on the Docker host itself (not in the same compose network), point `QbitUrl` at `http://host.docker.internal:8080` rather than `127.0.0.1` — `127.0.0.1` inside the container refers to the container, not the host. On Linux, uncomment the `extra_hosts` block in `docker-compose.yml`; Docker Desktop on Windows/Mac provides `host.docker.internal` automatically.
- If you use API-key authentication, put it in a local `.env` file (never committed — see `.gitignore`):

  ```text
  QBIT_API_KEY=qbt_your_key_here
  ```

Once running, the dashboard is available at:

```text
http://localhost:8090
```

It shows the current torrent, state, speed, connection status, and tails the newest log file.

# Defaults

```json
{
  "QbitUrl": "http://127.0.0.1:8080",
  "MinSpeedKiB": 500,
  "SlowSeconds": 180,
  "MetadataTimeoutSeconds": 180,
  "CheckIntervalSeconds": 10,
  "CooldownMinutes": 30,
  "RevisitGraceSeconds": 30,
  "StartupGraceSeconds": 45,
  "StatusLogEverySeconds": 60,
  "LogRetentionDays": 14,
  "DryRun": false
}
```

The user's real configuration is created during installation and is **not included in Git**.

# How the queue logic works

Example:

1. Torrent A downloads at 30 MiB/s → keep it.
2. Torrent A briefly drops to 200 KiB/s → wait.
3. Torrent A remains below 500 KiB/s for 3 minutes.
4. Stop Torrent A.
5. Move Torrent A to the bottom.
6. Start Torrent B.
7. Re-enable Torrent A so it remains queued for a later retry.

A recently skipped torrent that comes back during its cooldown gets only a short retry grace window. If it recovers above the configured threshold, the cooldown is cleared.

For magnet links, `metaDL` is treated separately: if qBittorrent remains on **Downloading metadata** for `MetadataTimeoutSeconds` (default 180 seconds), that torrent is rotated to the bottom and the next queued download gets a chance.

# Status

Double-click:

```text
status.cmd
```

Or run:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\status.ps1"
```

Installed logs are stored in:

```text
%LOCALAPPDATA%\qBitSmartQueue\logs
```

# Uninstall

Double-click:

```text
uninstall.cmd
```

No administrator rights are required.

# Configuration

After installation:

```text
%LOCALAPPDATA%\qBitSmartQueue\config.json
```

Important options:

- `MinSpeedKiB` — minimum acceptable speed
- `SlowSeconds` — time below threshold before rotating
- `MetadataTimeoutSeconds` — maximum time a magnet may remain in Downloading metadata before rotating
- `CooldownMinutes` — how long a recently skipped torrent is remembered
- `RevisitGraceSeconds` — short grace period if it returns during cooldown
- `DryRun` — log actions without changing the queue

# API-key authentication

For qBittorrent 5.2+, you can use an API key instead of localhost auth bypass.

Set it as a Windows user environment variable:

```powershell
[Environment]::SetEnvironmentVariable("QBIT_API_KEY", "qbt_your_key_here", "User")
```

Then sign out/in or restart the background process.

Do not commit API keys to `config.json`.

# Troubleshooting

### `403 Forbidden`

Check:

**Tools → Options → Web UI → Bypass authentication for clients on localhost**

Also verify that the port in `config.json` matches the Web UI port.

### `The file ... is not digitally signed`

Use `install.cmd`.

If installing manually, use:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\install.ps1" -StartNow
```

### More than one torrent downloads at once

Check:

- Maximum active downloads = `1`
- Do not count slow torrents in these limits = OFF
- No managed torrents are using Force Start

### Torrent is never moved

There must be another incomplete torrent in `queuedDL`. The tool will not stop a slow torrent if there is nothing useful to rotate to.

# Project files

```text
qbit-smart-queue.ps1
install.ps1
install.cmd
status.ps1
status.cmd
uninstall.ps1
uninstall.cmd
web-server.ps1
web/index.html
entrypoint.ps1
Dockerfile
docker-compose.yml
config.example.json
README.md
INSTALL.md
CHANGELOG.md
LICENSE
.gitignore
.dockerignore
```

`config.json`, logs, status, retry state and `.env` are intentionally ignored by Git.

# License

MIT
