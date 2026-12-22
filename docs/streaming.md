# Streaming and the Watcher (retired)

The legacy user-account Go Live streamer and alt-account Watcher are disabled in this fork. Their former launchers now exit with a retirement notice.

This fork does not include a Discord bot runtime or a Discord.js self-bot client. The standalone Node.js/FFmpeg tool installer in `lib/auto_install.py` only installs local system tools; it does not authenticate with Discord, join voice channels, or start a stream.

The previous setup and troubleshooting instructions on this page no longer apply to this fork. For current local toolchain installation, see the [README runtime tools section](../README.md#local-runtime-tools).
