import { syncIndex } from "@slotswap/domain/search/indexer";
import { redis } from "@slotswap/domain/redis";
import { database } from "@slotswap/database";
try {
  console.log(await syncIndex(true));
} catch {
  console.error(
    "Catalogue reindex failed. Check the node, mapping, and worker health.",
  );
  process.exitCode = 1;
} finally {
  redis().disconnect();
  await database().$disconnect();
  process.exitCode ??= 0;
}
