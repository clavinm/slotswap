import dotenv from "dotenv";
import { defineConfig } from "prisma/config";
if (!process.env.DATABASE_URL) dotenv.config({ quiet: true });
export default defineConfig({
  schema: "packages/database/prisma/schema.prisma",
  migrations: { path: "packages/database/prisma/migrations" },
  datasource: {
    url: process.env.DIRECT_DATABASE_URL || process.env.DATABASE_URL,
  },
});
