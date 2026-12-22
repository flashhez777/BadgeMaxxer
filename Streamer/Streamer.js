#!/usr/bin/env node
"use strict";

// The former user-account self-bot streamer has been retired.
// Use the separate official Discord bot runtime in ../Bot/launch.py instead.
// Discord bot accounts cannot start a user's desktop Go Live screen share.

console.error(
  "This legacy user-account streamer is disabled. See Bot/README.md for the supported official bot runtime.",
);
process.exitCode = 2;
