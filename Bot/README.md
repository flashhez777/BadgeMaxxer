# BadgeMaxxer Official Discord Bot

This is a separate, supported Discord bot application. It authenticates only with a **bot token** created in the Discord Developer Portal. It never accepts a normal user-account token.

## Setup

1. Create an application in the [Discord Developer Portal](https://discord.com/developers/applications).
2. Open **Bot** and create/reset the bot token.
3. Copy the application's numeric ID from **General Information**.
4. Invite the bot to your server with the `bot` and `applications.commands` OAuth2 scopes. It only needs the `Send Messages` permission to answer its ephemeral slash commands.
5. Set the environment variables in the same terminal used to start the bot.

Windows PowerShell:

```powershell
$env:BADGEMAXXER_BOT_TOKEN = "YOUR_BOT_TOKEN"
$env:BADGEMAXXER_BOT_CLIENT_ID = "YOUR_APPLICATION_ID"
$env:BADGEMAXXER_BOT_GUILD_ID = "YOUR_TEST_SERVER_ID" # optional; omit for global commands
py -3 .\Bot\launch.py --register
py -3 .\Bot\launch.py
```

Linux or macOS:

```sh
export BADGEMAXXER_BOT_TOKEN="YOUR_BOT_TOKEN"
export BADGEMAXXER_BOT_CLIENT_ID="YOUR_APPLICATION_ID"
export BADGEMAXXER_BOT_GUILD_ID="YOUR_TEST_SERVER_ID" # optional
python3 Bot/launch.py --register
python3 Bot/launch.py
```

The token is read from the environment and is never written to a file by this launcher. Do not commit it, paste it into source code, or share it.

## Automatic dependency setup

The launcher installs the Python requirements file and provisions Node.js, FFmpeg and the pinned npm dependencies before it starts the bot.

On Windows:
- Node.js 24.24.0 is downloaded from nodejs.org and SHA-256 verified.
- FFmpeg 9.1 Essentials is downloaded from Gyan's build distribution and SHA-256 verified. On Windows ARM64, it relies on Windows x64 emulation.
- The persistent binaries are installed per-user under `%LOCALAPPDATA%\BadgeMaxxer\tools`; administrator rights are not required.
- The user PATH is updated and the current process PATH is refreshed.
- Downloads, pip/npm caches, bootstrap errors and bot runtime logs are placed under `%TEMP%\BadgeMaxxer\official-bot`.
- Installs run without progress output. On failure, the launcher reports the temporary log location.

Set `BADGEMAXXER_SKIP_FFMPEG=1` before launch to skip the separate FFmpeg utility. FFmpeg is not needed by the two commands currently implemented.

On Linux/macOS, the launcher uses the existing package-manager setup in `lib/auto_install.py`. A package manager may request administrator authorization. Arch Linux is intentionally not provisioned automatically because `pacman -Syu` would upgrade the entire system; install Node.js 24.17+ and FFmpeg using your normal package-maintenance process first.

## Commands

- `/ping` — report that the bot is responding.
- `/about` — describe the supported official-bot scope.

This bot does not automate normal user accounts, generate account activity telemetry, or start a user's Go Live screen share. Discord's supported bot API does not provide the desktop Go Live screen-sharing workflow. The bot runtime is an API-compliant foundation, not a replacement for user-account badge progression.

See the [Discord bot documentation](https://docs.discord.com/developers/bots/overview) and [application commands documentation](https://docs.discord.com/developers/interactions/application-commands).
