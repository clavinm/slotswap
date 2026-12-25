import { expect, it } from "vitest";
import { database } from "@slotswap/database";
import { inventory } from "../../../packages/domain/tests/fixture";
import { requireTestServices } from "../../../packages/database/tests/local-target";
import { indexClient, indexAlias } from "@slotswap/domain/search/provider";
import { syncIndex } from "@slotswap/domain/search/indexer";

it.skipIf(!process.env.SEARCH_INDEX_INTEGRATION)(
  "rebuilds the test alias, replays changes and removes suspended inventory",
  async () => {
    requireTestServices();
    if (
      !/^slotswap-test-[a-z0-9-]+$/.test(indexAlias) ||
      !["127.0.0.1", "localhost"].includes(
        new URL(process.env.OPENSEARCH_URL!).hostname,
      )
    )
      throw Error("Dedicated test index required");
    const os = indexClient()!;
    if ((await os.indices.existsAlias({ name: indexAlias })).body)
      throw Error("Use a fresh test alias");
    const venue = await inventory();
    await venue.slot();
    const pair = venue.resource.id + ":" + venue.service.id;
    const ids = new Set<string>();
    try {
      await syncIndex(true);
      for (const name of Object.keys(
        (await os.indices.getAlias({ name: indexAlias })).body,
      ))
        ids.add(name);
      expect(
        (await os.get({ index: indexAlias, id: pair })).body._source.business,
      ).toBe(venue.business.name);
      await database().business.update({
        where: { id: venue.business.id },
        data: { name: "Updated " + venue.business.name },
      });
      await syncIndex();
      await syncIndex();
      expect(
        (await os.get({ index: indexAlias, id: pair })).body._source.business,
      ).toContain("Updated");
      await database().business.update({
        where: { id: venue.business.id },
        data: { status: "SUSPENDED" },
      });
      await syncIndex(true);
      for (const name of Object.keys(
        (await os.indices.getAlias({ name: indexAlias })).body,
      ))
        ids.add(name);
      expect(ids.size).toBe(2);
      expect((await os.exists({ index: indexAlias, id: pair })).body).toBe(
        false,
      );
    } finally {
      for (const name of ids)
        if (name.startsWith(indexAlias + "-v1-"))
          await os.indices.delete({ index: name });
    }
  },
  120000,
);
