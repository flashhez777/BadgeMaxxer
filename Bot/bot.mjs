import {
  Client,
  Events,
  GatewayIntentBits,
  MessageFlags,
  REST,
  Routes,
  SlashCommandBuilder,
} from "discord.js";

const token = process.env.BADGEMAXXER_BOT_TOKEN?.trim();
const applicationId = process.env.BADGEMAXXER_BOT_CLIENT_ID?.trim();
const guildId = process.env.BADGEMAXXER_BOT_GUILD_ID?.trim();

if (!token || !applicationId) {
  console.error(
    "Set BADGEMAXXER_BOT_TOKEN and BADGEMAXXER_BOT_CLIENT_ID before starting the official bot.",
  );
  process.exit(2);
}

const commands = [
  new SlashCommandBuilder()
    .setName("ping")
    .setDescription("Check whether the official BadgeMaxxer bot is responsive."),
  new SlashCommandBuilder()
    .setName("about")
    .setDescription("Show the supported capabilities of this official bot."),
].map((command) => command.toJSON());

const rest = new REST({ version: "10" }).setToken(token);

async function registerCommands() {
  const route = guildId
    ? Routes.applicationGuildCommands(applicationId, guildId)
    : Routes.applicationCommands(applicationId);

  await rest.put(route, { body: commands });
  console.log(
    guildId
      ? "Registered official bot commands for the configured test server."
      : "Registered official bot commands globally.",
  );
}

async function startBot() {
  const client = new Client({
    intents: [GatewayIntentBits.Guilds],
  });

  client.once(Events.ClientReady, (readyClient) => {
    console.log(`Official bot connected as ${readyClient.user.tag}.`);
  });

  client.on(Events.InteractionCreate, async (interaction) => {
    if (!interaction.isChatInputCommand()) return;

    try {
      if (interaction.commandName === "ping") {
        await interaction.reply({
          content: "Pong. The official Discord bot is responding.",
          flags: MessageFlags.Ephemeral,
        });
        return;
      }

      if (interaction.commandName === "about") {
        await interaction.reply({
          content:
            "BadgeMaxxer Official Bot uses Discord's supported bot and application-command APIs. " +
            "It does not log in as a user, generate user activity telemetry, or start Go Live screen sharing.",
          flags: MessageFlags.Ephemeral,
        });
        return;
      }

      await interaction.reply({
        content: "That command is not available.",
        flags: MessageFlags.Ephemeral,
      });
    } catch (error) {
      console.error(
        `Interaction failed: ${error?.code ?? error?.name ?? "unknown error"}`,
      );
      if (!interaction.replied && !interaction.deferred) {
        await interaction.reply({
          content: "The command failed. Check the bot's local log.",
          flags: MessageFlags.Ephemeral,
        }).catch(() => {});
      }
    }
  });

  try {
    await client.login(token);
  } catch (error) {
    console.error(
      `Discord bot login failed: ${error?.code ?? error?.name ?? "unknown error"}`,
    );
    process.exitCode = 1;
  }
}

if (process.argv.includes("--register")) {
  registerCommands().catch((error) => {
    console.error(
      `Command registration failed: ${error?.code ?? error?.name ?? "unknown error"}`,
    );
    process.exitCode = 1;
  });
} else {
  startBot();
}
