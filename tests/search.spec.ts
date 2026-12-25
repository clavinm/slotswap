import { test, expect } from "@playwright/test";
import { inventory } from "../packages/domain/tests/fixture";

test("search groups real inventory, preserves exact matches, and enforces explicit constraints", async ({
  request,
}) => {
  const venue = await inventory();
  const slot = await venue.slot();
  const run = async (q: string, extra: Record<string, string> = {}) => {
    const r = await request.get("/api/search", {
      params: { q, grouped: "true", ...extra },
    });
    expect(r.ok()).toBeTruthy();
    return r.json();
  };
  const exact = await run(venue.business.name);
  expect(exact.items.map((o: { id: string }) => o.id)).toContain(slot.id);
  expect(exact.items[0].availableCount).toBeGreaterThanOrEqual(1);
  expect(exact.originalQuery).toEqual(venue.business.name);
  expect((await run(venue.business.name, { max: "0" })).items).toEqual([]);
  const nearby = await run("court near me within 5 km");
  expect(nearby.needsLocation).toBe(true);
  expect(nearby.items).toEqual([]);
  const suggestions = await request.get("/api/search/suggestions", {
    params: { q: venue.business.name },
  });
  expect((await suggestions.json()).suggestions).toContainEqual(
    expect.objectContaining({
      group: "Businesses",
      label: venue.business.name,
    }),
  );
  expect((await request.get("/api/search/history")).status()).toBe(401);
});
test("Tulu activity searches return the matching bookable service in the requested locality", async ({
  request,
}) => {
  const locality = "Testarea" + crypto.randomUUID().slice(0, 8);
  const cases = [
    ["Sports courts", "Badminton court", "ಬ್ಯಾಡ್ಮಿಂಟನ್ ಕೋರ್ಟ್"],
    ["Sports courts", "Football turf", "ಫುಟ್ಬಾಲ್ ಟರ್ಫ್"],
    ["Restaurants", "Dining table", "ರೆಸ್ಟೋರೆಂಟ್ ಟೇಬಲ್"],
    ["Gaming centres", "Console session", "ಗೇಮಿಂಗ್ ಸೆಂಟರ್"],
    ["Coworking", "Shared desk", "ಕೋವರ್ಕಿಂಗ್ ಡೆಸ್ಕ್"],
    ["Fitness", "Yoga class", "ಯೋಗ"],
    ["Studios", "Photo studio", "ಫೋಟೋ ಸ್ಟುಡಿಯೋ"],
    ["Hotels", "Double room", "ಹೋಟೆಲ್ ರೂಮ್"],
  ];
  for (const [category, service] of cases) {
    const venue = await inventory({ category, service, locality });
    await venue.slot();
  }
  for (const [, service, phrase] of cases) {
    const result = await request.get("/api/search", {
      params: { q: `ಎಂಕ್ ${locality} ${phrase} ಬೋಡು`, grouped: "true" },
    });
    expect(result.ok()).toBe(true);
    const body = await result.json();
    expect(body.total, phrase).toBe(1);
    expect(body.items[0]).toMatchObject({ service, locality });
  }
});

test("voice handles a denied microphone and recovers without blocking typing", async ({
  page,
}) => {
  await page.route("**/api/search/voice", (route) =>
    route.fulfill({ json: { available: true, maxSeconds: 15 } }),
  );
  await page.addInitScript(() => {
    Object.defineProperty(navigator.mediaDevices, "getUserMedia", {
      value: async () => {
        throw new DOMException("denied", "NotAllowedError");
      },
    });
  });
  await page.goto("/marketplace");
  await page
    .getByRole("button", { name: "Voice search", exact: true })
    .last()
    .click();
  await expect(
    page.getByRole("alert").filter({ hasText: "Allow microphone access" }),
  ).toBeVisible();
  await page.keyboard.press("Escape");
  await page
    .getByRole("combobox", { name: "Search appointments" })
    .fill("court");
});
test("voice sends a spoken salon request directly to matching results", async ({
  page,
}) => {
  await page.addInitScript(() => {
    Object.defineProperty(navigator.mediaDevices, "getUserMedia", {
      value: async () => {
        const audio = new AudioContext();
        const tone = audio.createOscillator();
        const dest = audio.createMediaStreamDestination();
        tone.connect(dest);
        tone.start();
        Object.assign(window, { testTrack: dest.stream.getAudioTracks()[0] });
        return dest.stream;
      },
    });
  });
  let uploads = 0;
  await page.route("**/api/search/voice", (route) => {
    if (route.request().method() === "GET")
      return route.fulfill({ json: { available: true, maxSeconds: 2 } });
    uploads++;
    expect(route.request().postDataBuffer()?.byteLength).toBeGreaterThan(100);
    return route.fulfill({
      json: { transcript: "Find me some salons.", searchQuery: "salons" },
    });
  });
  await page.goto("/marketplace");
  await page
    .getByRole("button", { name: "Voice search", exact: true })
    .last()
    .click();
  await expect(page.getByRole("heading", { name: "Listening…" })).toBeVisible();
  await expect(page).toHaveURL(/q=salons/);
  await expect(
    page.getByRole("combobox", { name: "Search appointments" }),
  ).toHaveValue("salons");
  expect(
    await page.evaluate(
      () =>
        (window as Window & { testTrack?: MediaStreamTrack }).testTrack
          ?.readyState,
    ),
  ).toBe("ended");
  expect(uploads).toBe(1);
});

test("silence releases the microphone and skips the paid transcription request", async ({
  page,
}) => {
  await page.addInitScript(() => {
    Object.defineProperty(navigator.mediaDevices, "getUserMedia", {
      value: async () => {
        const ctx = new AudioContext();
        await ctx.resume();
        const source = ctx.createConstantSource();
        source.offset.value = 0;
        const dest = ctx.createMediaStreamDestination();
        source.connect(dest);
        source.start();
        return dest.stream;
      },
    });
  });
  let uploads = 0;
  await page.route("**/api/search/voice", (route) => {
    if (route.request().method() === "POST") uploads++;
    return route.fulfill({ json: { available: true, maxSeconds: 2 } });
  });
  await page.goto("/marketplace");
  await page
    .getByRole("button", { name: "Voice search", exact: true })
    .last()
    .click();
  await expect(
    page.getByText("Couldn’t hear you clearly. Please try again."),
  ).toBeVisible();
  expect(uploads).toBe(0);
});

test("live transcription stays disabled by default and rejects an invalid audio capability", async ({
  request,
}) => {
  expect((await request.post("/api/search/voice/live")).status()).toBe(503);
  expect(
    (await request.patch("/api/search/voice/live", { data: "audio" })).status(),
  ).toBe(400);
});
