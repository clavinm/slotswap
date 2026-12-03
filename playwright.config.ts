import { defineConfig } from "@playwright/test";
const baseURL = "http://127.0.0.1:3478";
export default defineConfig({
  testDir: "./tests",
  tsconfig: "./apps/web/tsconfig.json",
  use: {
    baseURL,
    channel: process.env.PLAYWRIGHT_CHANNEL || undefined,
    colorScheme: "light",
  },
  webServer: {
    env: { PAYMENT_GATEWAY: "local-simulation" },
    command:
      "npm run start -w @slotswap/web -- --hostname 127.0.0.1 --port 3478",
    url: baseURL,
    reuseExistingServer: false,
  },
});
