<div align="center">

<p align="center">&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;<img src="https://github.com/ItzMeShadow999/My-assets/blob/main/Mxx.png?raw=true" alt="BadgeMaxxer" width="240" /></p>

# BadgeMaxxer

**Discord utilities with a separate, official bot runtime.**

<p align="center">
  <img src="https://img.shields.io/badge/python-3.9%2B-EDCB40?style=for-the-badge&logo=python&logoColor=white&labelColor=1a1a1a" alt="Python 3.9+" />
  <img src="https://img.shields.io/badge/platform-Windows%20%7C%20Linux%20%7C%20macOS%20%7C%20Android-EDCB40?style=for-the-badge&labelColor=1a1a1a" alt="Windows | Linux | macOS | Android" />
  <img src="https://img.shields.io/badge/dependencies-Python%20%7C%20Node.js%20%7C%20FFmpeg-C9A40E?style=for-the-badge&labelColor=1a1a1a" alt="Python | Node.js | FFmpeg" />
  <a href="https://github.com/ItzMeShadow999/BadgeMaxxer/stargazers">
    <img src="https://img.shields.io/github/stars/ItzMeShadow999/BadgeMaxxer?style=for-the-badge&logo=github&logoColor=white&color=EDCB40&labelColor=1a1a1a" alt="GitHub stars" />
  </a>
</p>

<p align="center">
  <img src="https://github.com/mezotv/discord-badges/raw/main/assets/game-time/eternal.svg" alt="Game Time icon" height="20" />
  <img src="https://img.shields.io/badge/Game%20Time-Supported-EDCB40?style=flat-square&labelColor=1a1a1a" alt="Game Time" />
  <img src="https://github.com/mezotv/discord-badges/raw/main/assets/game-variety/universalist.svg" alt="Game Variety icon" height="20" />
  <img src="https://img.shields.io/badge/Game%20Variety-Supported-EDCB40?style=flat-square&labelColor=1a1a1a" alt="Game Variety" />
  <img src="https://img.shields.io/badge/Official%20Bot-Available-EDCB40?style=flat-square&labelColor=1a1a1a" alt="Official Discord Bot" />
<a href="https://discord.gg/DTEBqvv9fb">
  <img src="https://img.shields.io/discord/1573044682051551262?label=BadgeMaxxer%20Inc.&style=flat-square&logo=discord&logoColor=white&color=EDCB40&labelColor=1a1a1a" alt="BadgeMaxxer Inc. Discord" />
</a>
  
</p>

</div>

---

## What it does

BadgeMaxxer is a terminal-based Discord utility. The former user-account Go Live streamer and alt-account Watcher are retired; supported bot interactions now use an official Discord application:

| Badge | Status | How |
|---|---|---|
| Game Time | Supported | Stand-in games on the Discord desktop app (recommended). Or the Endpoint run: 0.472h per title, up to 24h a day, no Discord app needed, but Discord might not count it. |
| Game Variety | Supported | Short sessions across the whole catalog of games Discord detects. |
| Go Live Streaming | Retired | The legacy user-account streamer has been disabled. |

The official bot uses a bot token and application commands. It does not automate a normal user account, send user activity telemetry, start Go Live screen sharing, or change user badge progress.

## Disclaimer

The remaining legacy Game Time features use a normal user-account token and generated activity telemetry, which may violate Discord's Terms of Service and can result in account action. The official bot runtime uses a separate bot token and does not perform those actions. This project is not affiliated with Discord.

## Install

One command per system. It downloads BadgeMaxxer, checks every file against the release checksums, installs what it needs and starts BadgeMaxxer. The guides go through it step by step.

### Windows

Open PowerShell (not Command Prompt) and run:

```powershell
irm https://github.com/ItzMeShadow999/BadgeMaxxer/releases/latest/download/install.ps1 | iex
```

It installs into `%USERPROFILE%\BadgeMaxxer`. Guide: [docs/windows.md](docs/windows.md#install)

### Linux

Open a terminal and run:

```sh
curl -fsSL https://github.com/ItzMeShadow999/BadgeMaxxer/releases/latest/download/install.sh | sh
```

If the terminal says `curl: command not found`, install curl first (Debian and Ubuntu: `sudo apt install curl`). It installs into `~/BadgeMaxxer`. Guide: [docs/linux.md](docs/linux.md#install)

### macOS

If you do not have Python 3.9 or newer yet, install it from https://www.python.org/downloads/ first. Then open Terminal and run:

```sh
curl -fsSL https://github.com/ItzMeShadow999/BadgeMaxxer/releases/latest/download/install.sh | sh
```

It installs into `~/BadgeMaxxer`. Guide: [docs/macos.md](docs/macos.md#install)

### Android

In Termux, run the same command:

```sh
curl -fsSL https://github.com/ItzMeShadow999/BadgeMaxxer/releases/latest/download/install.sh | sh
```

A phone often breaks a long line when you copy it. The [Android guide](docs/android.md#install) has the same command in short lines, and the extra steps for Streaming, which needs proot-distro Debian.

### Server mode (Linux)

On a Linux server or VPS, the legacy Go Live streamer is retired. Use [the official bot](Bot/README.md) for supported bot commands.

```sh
curl -fsSL https://github.com/ItzMeShadow999/BadgeMaxxer/releases/latest/download/install.sh | sh -s -- --server
```

After the first setup, log out and back in once (over SSH: `exit`, then ssh in again), so the `badgemaxxer` command is found. Then `badgemaxxer status` shows what runs. Guide: [docs/server.md](docs/server.md#what-it-does)

### First start

The install command starts BadgeMaxxer right away. The remaining legacy Game Time utilities may request existing account credentials. The separate official bot uses its own bot token set in environment variables.

Step by step: [Windows](docs/windows.md#first-start), [Linux](docs/linux.md#first-start), [macOS](docs/macos.md#first-start), [Android](docs/android.md#first-start)

## Start BadgeMaxxer again

No shortcut is created. On Windows, in PowerShell:

```powershell
py -3 "$env:USERPROFILE\BadgeMaxxer\BadgeMaxxer.py"
```

If `py` is not found, use `python` instead of `py -3`.

On Linux, macOS and Android (Termux):

```sh
~/BadgeMaxxer/.venv/bin/python ~/BadgeMaxxer/BadgeMaxxer.py
```

If you installed it inside proot-distro Debian, run `proot-distro login debian` first. Running the install command again also works: it updates BadgeMaxxer and starts it.

## Update

Close BadgeMaxxer before updating. The installer replaces program files and preserves your existing `session.json` and local application data.

## Guides

- [Windows](docs/windows.md): [Install](docs/windows.md#install) · [First start](docs/windows.md#first-start) · [Start again](docs/windows.md#start-badgemaxxer-again) · [Update](docs/windows.md#update) · [Game Time](docs/windows.md#game-time) · [Uninstall](docs/windows.md#uninstall) · [Problems](docs/windows.md#problems)
- [Linux](docs/linux.md): [Install](docs/linux.md#install) · [First start](docs/linux.md#first-start) · [Start again](docs/linux.md#start-badgemaxxer-again) · [Update](docs/linux.md#update) · [Game Time](docs/linux.md#game-time) · [Uninstall](docs/linux.md#uninstall) · [Problems](docs/linux.md#problems)
- [macOS](docs/macos.md): [Install](docs/macos.md#install) · [First start](docs/macos.md#first-start) · [Start again](docs/macos.md#start-badgemaxxer-again) · [Update](docs/macos.md#update) · [Game Time](docs/macos.md#game-time) · [Uninstall](docs/macos.md#uninstall) · [Problems](docs/macos.md#problems)
- [Android (Termux)](docs/android.md): [Install](docs/android.md#install) · [First start](docs/android.md#first-start) · [Start again](docs/android.md#start-badgemaxxer-again) · [Update](docs/android.md#update) · [Game Time](docs/android.md#game-time) · [Uninstall](docs/android.md#uninstall) · [Problems](docs/android.md#problems)
- [Official Discord bot](Bot/README.md): bot setup, automatic dependency installation and supported commands
- [Server mode (Linux)](docs/server.md): [Install](docs/server.md#install) · [Commands](docs/server.md#commands) · [Several accounts](docs/server.md#several-accounts) · [Update](docs/server.md#update) · [Uninstall](docs/server.md#uninstall) · [Problems](docs/server.md#problems)
- [Troubleshooting](docs/troubleshooting.md): error messages, what they mean and how to fix them

## Features

- **Game Time**: two ways to send playtime, and Discord counts at most 24h of it a day. **Stand-ins** (recommended) run small stand-in programs named like real games on the Discord desktop app of the same computer for hours, and default to 3 games for 10h each. The **Endpoint run** sends the whole detectable catalog title by title, 0.472h each, with no Discord app needed, but Discord might not count it. Run it by hand, or set up a daily task (Windows Task Scheduler, or cron on a Linux desktop) that continues where the last run stopped and catches up when the computer was off. Stand-ins do not work on a phone, the Endpoint run does. See [Game Time](#game-time).
- **Game Variety**: the whole detectable catalog, short sessions. Defaults to all titles for 1h each, titles not sent before go first.
- **Legacy Streaming and Watcher**: retired. Their normal-user account automation entry points are blocked.
- **Level up all**: runs Game Variety only; the former Streaming step is disabled.
- **Official Discord Bot**: `Bot/launch.py` installs its runtime and runs `/ping` and `/about` through a bot account. See [Bot setup](Bot/README.md).
- **Inspect Discord Profile & Badges**: lists the badges on your profile and your progress on the level badges.
- **Tray icon (Linux desktops)**: while the main menu runs, an icon shows the current application state, with **Quit BadgeMaxxer** in its menu. Set `BADGEMAXXER_NO_TRAY=1` to turn it off ([details](docs/linux.md#tray-icon)).
- **Server mode (Linux)**: the streamer runs 24/7 on a server or VPS, see [Server mode](#server-mode-linux).

## Menu

Move with the arrow keys (or k and j), Enter selects, Esc or q goes back (in the main menu it quits BadgeMaxxer).

| Menu option | What it does |
|---|---|
| Level up all | Game Variety only; the retired user-account Streaming feature is no longer started |
| Game Time | Stand-in games on the Discord desktop app, Mobile Stand-ins in real time (no Discord app needed, Node.js 22 or newer), or the Endpoint run (no Discord app needed, by hand or every day) |
| Game Variety | Short sessions across many games |
| Streaming | Retired legacy user-account feature |
| Start Watcher | Retired legacy user-account feature |
| Inspect Discord Profile & Badges | Existing profile inspector; not part of the official bot runtime |
| Manage Accounts > Switch Account | Use another saved account |
| Manage Accounts > Add Another Account | Log in with another Discord account and save it |
| Manage Accounts > Forget Account | Removes a saved account with its stored token and its Mobile Stand-ins progress |
| Manage Accounts > Refresh Credentials & Cookie | One menu: refresh with the current token and cookie, enter a new token, fetch the cookies again or paste a cookie, then it refreshes the analytics token |
| Manage Accounts > Configure Executable Fingerprint | Optional, Windows only |
| Exit | Quit, after a short closing animation ([skip it](docs/troubleshooting.md#closing-animation)) |

## Game Time

Pick one of three modes in the **Game Time** menu. Discord counts at most 24h of Game Time a day, and nothing in this tool can lift that.

| Mode | What it does |
|---|---|
| Stand-ins (recommended) | Runs real stand-in games on the Discord desktop app of the same computer for hours. Not on a phone |
| Mobile Stand-ins | Plays one game at a time in real time through Discord's servers, with the account BadgeMaxxer uses. No Discord app needed, made for phones. Needs Node.js 22 or newer ([details](docs/android.md#mobile-stand-ins)) |
| Endpoint run | Sends 0.472h for each title of the detectable catalog, up to 24h a day (50 titles). No Discord app needed, it also works on a phone. BadgeMaxxer marks it `might not work`, Discord may not count it |

Step by step for your system: [Windows](docs/windows.md#game-time), [Linux](docs/linux.md#game-time), [macOS](docs/macos.md#game-time), [Android](docs/android.md#game-time)

### Endpoint run

- **Manual** runs today's batch now.
- **Auto** sets up a daily task (time of day, default 09:00), removes it, or shows its status. The task is called `BadgeMaxxer Game Time` in Windows Task Scheduler, the full task also runs on battery and runs late when the PC was off or asleep at that time. If Windows refuses the full task, a basic form is set up that does neither (see [Windows](docs/windows.md#game-time)). On a Linux desktop it is a cron line marked `# BadgeMaxxer Game Time`, so cron has to be installed and running: it checks every hour and opens a terminal window once the time has passed, also later that day when the computer was off at that time. On macOS and Android run Manual once a day, or start `--run` from your own scheduler.
- Each run reuses your saved token, fetches a fresh cookie (a saved `cf_clearance` is kept) and continues with the next titles after the last one sent. If a batch is refused, the run stops and the next one continues from that title. A `401` or `403` means the credentials need a refresh: use **Manage Accounts** > **Refresh Credentials & Cookie**. When every title has been sent once, it says so and you can remove the daily task.
- It needs a saved account token and a passed GitHub star and follow check, so run BadgeMaxxer once and log in first.
- Progress is kept in `GameTime/gametime_auto.json`, for this install and not for a Discord account: after you switch accounts the next run goes on after the last title sent, and the 24h a day count carries over. Only one run can be active at a time.

### Without the menu

For your own scheduler or a quick check, start `GameTime/GameTime.py` with the Python that runs BadgeMaxxer. Windows (PowerShell):

```powershell
py -3 "$env:USERPROFILE\BadgeMaxxer\GameTime\GameTime.py" --run
```

Linux, macOS and Android:

```sh
~/BadgeMaxxer/.venv/bin/python ~/BadgeMaxxer/GameTime/GameTime.py --run
```

| Option | Meaning |
|---|---|
| `--run` | Run today's batch now (the default) |
| `--install` | Create the daily task |
| `--remove` | Delete the daily task |
| `--status` | Show progress and whether the daily task exists |
| `--at HH:MM` | Start time for `--install` (default 09:00) |
| `--due HH:MM` | Used by the Linux cron line: exit code 0 when that time has passed, hours are left for today and no run was started today |

Exit codes: 0 done, 1 failed, 2 wrong usage (or no daily task on this system), 3 another run is already active.

### Stand-ins

Runs the chosen games on the Discord desktop app of the same computer, the same time for every game or a different time for each. Levels: 1h (Dabbler), 3h (Regular), 10h (Grinder) or 24h (No-Lifer) per game, or custom hours up to 24, at least 10 minutes. **Quick** picks random games, 3 games for 10h each by default. For each game it copies a small harmless program into a temporary folder under the game's executable name and runs it. On Windows that program is built once with the `csc.exe` that ships with .NET Framework and kept as `lib/badgemaxxer_stub_<hash>.exe`, if that does not work it uses a system program.

The Discord desktop app has to run on that computer, logged in to the account you level. BadgeMaxxer starts it when it is closed. On Linux, start BadgeMaxxer without `sudo`, because Discord only sees the games of its own user. Stand-ins do not work on a phone (Termux), use the Endpoint run there.

## Official Discord bot

The supported Discord integration is a separate application in `Bot/`. It authenticates with a bot token and uses Discord's official Gateway and application-command APIs. It provides `/ping` and `/about`.

The former user-account Go Live streamer and alt-account Watcher are retired and blocked in the main menu. Discord's public bot APIs do not provide the desktop client Go Live screen-sharing workflow or user-account badge progression.

Start with [Bot/README.md](Bot/README.md). The launcher silently installs its Python requirements, Node.js 24.24.0, FFmpeg 9.1 Essentials and the pinned npm dependency. On Windows, downloads, caches and logs stay under `%TEMP%\BadgeMaxxer\official-bot`; portable tools persist under `%LOCALAPPDATA%\BadgeMaxxer\tools`. It updates the current process PATH and the current user's PATH without machine-wide changes.

## Requirements

- Windows, Linux or macOS for the official bot runtime.
- Python 3.9 or newer. The bootstrap uses the Python standard library and installs `truststore` on Python 3.10 or newer.
- Node.js 24.17 or newer. The official bot launcher provisions Node.js 24.24.0 and `discord.js` 14.28.1 automatically.
- FFmpeg 9.1 Essentials is installed as a separate media utility by default. It is not used to start a Discord Go Live screen share. Set `BADGEMAXXER_SKIP_FFMPEG=1` to skip it.

## What the installers do

The repository installers download the project files and verify them against the release's `SHA256SUMS`. They install core Python requirements when needed and preserve `session.json`.

The separate official bot launcher performs dependency setup when started:

- Python requirements are installed quietly with pip cache and logs under the temporary workspace.
- On Windows, Node.js 24.24.0 and FFmpeg 9.1 Essentials are downloaded into `%TEMP%`, verified against pinned SHA-256 digests, and installed per-user under `%LOCALAPPDATA%\BadgeMaxxer\tools`.
- npm cache, pip cache, and install/runtime logs stay under `%TEMP%\BadgeMaxxer\official-bot`.
- The current process PATH and the current user's Windows PATH are updated; no machine-wide PATH changes or administrator elevation are used.
- Linux/macOS use the existing system package-manager integration. System package managers may require authorization.

## Verified installs

The installers verify each downloaded project file against the release's `SHA256SUMS` before replacing it. A checksum mismatch aborts installation. The official Node.js and FFmpeg archives are independently SHA-256 verified before extraction.

To pin an exact release version, set `BADGEMAXXER_TAG` before running the installer. Your local `session.json` is never overwritten.

## Files

Installed:

| File | Purpose |
|---|---|
| `BadgeMaxxer.py` | The main tool and menu |
| `lib/secret_store.py` | Keeps tokens out of plaintext: Windows DPAPI, Linux desktop keyring, and the masked token prompt. The `lib/` folder must sit next to `BadgeMaxxer.py` |
| `lib/tray.py`, `lib/icon.png` | Linux only: the tray icon of the main menu and of the server mode |
| `lib/auto_install.py` | Quiet, temporary-cache bootstrap for the separate official bot runtime |
| `GameTime/GameTime.py` | Game Time menu, Endpoint run and daily task. Also runs on its own with `--run`, `--install`, `--remove` and `--status` |
| `GameTime/StandIns.py` | Game Time Stand-ins: real games on the Discord desktop app |
| `GameTime/StandInsTermux.js` | Game Time Mobile Stand-ins (Node.js 22 or newer), started from the Game Time menu |
| `Watcher/stream_watcher.py` | Retired entry point; exits with a migration notice |
| `Streamer/Streamer.js` | Retired legacy streamer entry point; exits with a migration notice |
| `Streamer/package.json` | Empty compatibility manifest for the retired streamer entry point |
| `Bot/launch.py` | Quietly installs the official bot runtime and launches the bot |
| `Bot/launch.py` | Quietly installs the official bot runtime and launches the bot |
| `Bot/bot.mjs` | Official Discord bot with `/ping` and `/about` application commands |
| `Bot/package.json` | Pinned official bot Node.js dependency |
| `Bot/README.md` | Official bot setup and dependency documentation |
| `Bot/README.md` | Official bot setup and dependency documentation |
| `Server/server.py` | Legacy Linux server wrapper; the retired Go Live streamer no longer starts |
| `requirements.txt` | Core Python dependency: `truststore` on Python 3.10 or newer |

The official bot has its own setup guide: [Bot/README.md](Bot/README.md).

Created while it runs:

| File | Purpose |
|---|---|
| `session.json` | Existing application account credentials and local settings (created on first run) |
| `session.json.broken-<time>` | A `session.json` that could not be read, moved aside, BadgeMaxxer then starts fresh |
| `data/games.json` | Cached games catalog from `cdn.discordapp.com/detectables/games.json`. Delete it to refresh. |
| `.venv/` | Linux, macOS and Android: the virtual environment with the Python packages (made by `install.sh`) |
| `GameTime/gametime_auto.json` | Progress of the Endpoint run for this install, created on its first run |
| `GameTime/gametime_auto.lock` | Keeps two Endpoint runs from overlapping while one is active |
| `GameTime/gametime_mobile_<account ID>.json` | Progress of Mobile Stand-ins for each account. `gametime_mobile_catalog.json` and `gametime_mobile_desktop.json` next to it are caches of the games catalog and of Discord's client version |
| `GameTime/gametime_run.cmd` | Windows only: the small starter that the daily task calls. Made when you set the task up, deleted by `--remove` |
| `lib/stubs/` | Temporary folders for Game Time stand-ins (in `~/Downloads` if `lib/` cannot be written) |
| `lib/badgemaxxer_stub_<hash>.exe` | Windows only: the small stand-in program that Stand-ins builds on first use with .NET's `csc.exe` |

Everything in this table is in `.gitignore`. Some of these files hold tokens: never share or commit them.

## Notes

- `session.json` stores credentials required by existing application features, protected using Windows DPAPI or the configured Linux keyring. The separate official bot uses `BADGEMAXXER_BOT_TOKEN` from the process environment and never persists it.
- The GitHub login is only used to check your star and follow, and requests no scopes (public read only). To revoke it, remove the app under GitHub Settings > Applications.
- While BadgeMaxxer runs, the Discord desktop app on the same computer shows what it is doing in your Discord status (Rich Presence), but only when that app is logged into the same account as BadgeMaxxer. Otherwise BadgeMaxxer leaves your status alone.
- `CERTIFICATE_VERIFY_FAILED` on Windows: open https://github.com once in your browser so Windows downloads the missing root certificate, run the installer again to get `truststore`, or turn off HTTPS scanning in your antivirus.

## Maintainer notes

 - The release workflow checks that the Windows and Unix installer file lists match the checksum manifest, including the official bot runtime files.

## Contributors

<div align="center">
<table>
  <tr>
    <td align="center" width="140">
      <a href="https://discord.com/users/1065604516399026176"><img src="https://cdn.discordapp.com/avatars/1065604516399026176/43d51cebe305c472263d01a60a37b9a6.webp?size=1536" width="100" height="100" alt="literally.shadow"></a><br>
      <sub><b>literally.shadow</b></sub>
    </td>
    <td align="center" width="140">
      <a href="https://discord.com/users/722068753617125466"><img src="https://cdn.discordapp.com/avatars/722068753617125466/8560f8b26a5f59636a9e3d465a865fa1.webp?size=1280" width="100" height="100" alt="rockykln"></a><br>
      <sub><b>rockykln</b></sub>
    </td>
    <td align="center" width="140">
      <a href="https://discord.com/users/1003968507517607976"><img src="https://cdn.discordapp.com/avatars/1003968507517607976/fd40a69b246901bd7b68dc37a8612745.webp?size=1280" width="100" height="100" alt="wept"></a><br>
      <sub><b>wept</b></sub>
    </td>
  </tr>
</table>
</div>

<div align="center">

<sub>Made by <a href="https://github.com/ItzMeShadow999">ItzMeShadow999</a></sub>

</div>

<sub><sub><sub><sub><sub><b>Credits</b></sub></sub></sub></sub></sub>
<br>
<sub><sub><sub><sub><sub>BadgeMaxxer is built on the discord-badge-spoofer by revere-group</sub></sub></sub></sub></sub>
