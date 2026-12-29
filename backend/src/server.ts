import { loadConfig } from './config/env.js';
import { createReelGathaApp } from './app.js';

const config = loadConfig();
const { app, db } = createReelGathaApp(config);

const server = app.listen(config.port, () => {
  console.log(
    `ReelGatha Backend listening on ${config.publicBaseUrl} (port=${config.port}, db=${config.dbMode}, storage=${config.storageMode}, razorpay=${config.razorpayMode})`,
  );
});

async function shutdown(signal: string) {
  console.log(`Received ${signal}, closing ReelGatha backend...`);
  server.close(async () => {
    await db.close();
    process.exit(0);
  });
}

process.on('SIGINT', () => void shutdown('SIGINT'));
process.on('SIGTERM', () => void shutdown('SIGTERM'));
