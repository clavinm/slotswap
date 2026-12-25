import type { NextConfig } from "next";
import { existsSync } from "node:fs";
import { resolve } from "node:path";

// npm runs this workspace with apps/web as its working directory.
const localSettings = resolve(__dirname, "../../.env");
if (existsSync(localSettings)) process.loadEnvFile(localSettings);
const config: NextConfig = {
  serverExternalPackages: ["@opensearch-project/opensearch", "mediabunny"],
  transpilePackages: ["@slotswap/database", "@slotswap/domain"],
};
export default config;
