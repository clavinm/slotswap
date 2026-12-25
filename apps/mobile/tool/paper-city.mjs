import sharp from "sharp";
import { readFile, writeFile } from "node:fs/promises";
import { fileURLToPath } from "node:url";

// Original cut-paper artwork. Export individual transparent planes so both
// clients can move the scenery independently of the text and interaction area.
const root = fileURLToPath(new URL("../", import.meta.url));
const web = root + "../web/public/festivals/";
const mobile = root + "assets/festivals/";
const themes = JSON.parse(
  await readFile(root + "../web/src/features/festivals/catalogue.json", "utf8"),
);
const colors = {
  diwali: [
    "#35174f",
    "#814e93",
    "#bf79a1",
    "#f39d80",
    "#964c86",
    "#472150",
    "#f8b570",
  ],
  christmas: [
    "#082a45",
    "#23668b",
    "#70a7be",
    "#df6562",
    "#366486",
    "#153558",
    "#e9f6ff",
  ],
  newyear: [
    "#171740",
    "#4d439d",
    "#887ace",
    "#ea9980",
    "#5c4f98",
    "#25234f",
    "#f6cb8c",
  ],
  sankranti: [
    "#133a6b",
    "#4b91bb",
    "#f2b07a",
    "#ef8252",
    "#655593",
    "#28395e",
    "#ffd181",
  ],
  eid: [
    "#06373f",
    "#35857b",
    "#85b599",
    "#efbc86",
    "#438487",
    "#114451",
    "#ffda87",
  ],
  holi: [
    "#651d58",
    "#b64b88",
    "#f69f80",
    "#ef6180",
    "#58439c",
    "#5c2159",
    "#ffcd56",
  ],
  onam: [
    "#0b423a",
    "#4b9365",
    "#ccbd67",
    "#ffd88f",
    "#9b5039",
    "#153f39",
    "#ffac42",
  ],
};
const many = (n, f) => Array.from({ length: n }, (_, i) => f(i)).join("");
const path = (d, fill, extra = "") =>
  `<path d="${d}" fill="${fill}" ${extra}/>`;
const rect = (x, y, w, h, c, r = 0) =>
  `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="${r}" fill="${c}"/>`;
const ellipse = (x, y, a, b, c) =>
  `<ellipse cx="${x}" cy="${y}" rx="${a}" ry="${b}" fill="${c}"/>`;
const group = (transform, content, attrs = "") =>
  `<g transform="${transform}" ${attrs}>${content}</g>`;
const at = (x, y, body, scale = 1) =>
  group(`translate(${x} ${y}) scale(${scale})`, body);
const shade = (body, depth = 1) =>
  `<g filter="url(#shadow${depth})">${body}</g>`;
const line = (d, c, w = 1) =>
  path(d, "none", `stroke="${c}" stroke-width="${w}"`);
const grad = (id, a, b) =>
  `<linearGradient id="${id}" x2=".25" y2="1"><stop stop-color="${a}"/><stop offset="1" stop-color="${b}"/></linearGradient>`;
const defs = (a, b, c, d, e, f, g) => `<defs>
${many(3, (i) => `<filter id="shadow${i}" x="-50%" y="-50%" width="200%" height="220%"><feGaussianBlur in="SourceAlpha" stdDeviation="${[1.6, 4, 8][i]}"/><feOffset dx="${[-1, -3, -6][i]}" dy="${[2, 5, 10][i]}" result="off"/><feFlood flood-color="#150821" flood-opacity="0.58"/><feComposite in2="off" operator="in"/><feMerge><feMergeNode/><feMergeNode in="SourceGraphic"/></feMerge></filter>`)}
${grad("sky", a, b)}${grad("hill", c, b)}${grad("face", d, g)}${grad("side", e, f)}${grad("wall", g, d)}
${grad("light", "#fffcca", "#ffac32")}${grad("gold", "#fff79e", "#ff8619")}${grad("red", "#ff9e33", "#d92c31")}
<radialGradient id="halo"><stop stop-color="#fff5a9" stop-opacity=".87"/><stop offset=".46" stop-color="#ff9a23" stop-opacity=".42"/><stop offset="1" stop-color="#ff8930" stop-opacity="0"/></radialGradient>
</defs>`;
const ink = (id) => "url(#" + id + ")";
function star(x, y, r, fill, n = 5) {
  return path(
    many(n * 2, (i) => {
      const t = (i * Math.PI) / n,
        l = r * (i % 2 ? 0.46 : 1);
      return (
        (i ? " L" : "M") + (x + l * Math.sin(t)) + " " + (y - l * Math.cos(t))
      );
    }) + "Z",
    fill,
  );
}
function cloud(x, y, s, color) {
  const edge =
    "M0 28 Q-1 15 15 15 C13 -2 43 -10 49 10 Q67 5 69 21 Q89 17 93 33 L4 33 Q0 33 0 28Z";
  return at(
    x,
    y,
    shade(
      path(edge, color) +
        line(
          "M3 22 Q7 14 16 16 C16 -2 42 -8 49 12 Q66 6 68 22 Q84 17 92 32",
          "#ffffff57",
          0.8,
        ),
    ),
    s,
  );
}
function trees(x, y, s, c, kind) {
  const trunk = path("M-4 16 Q-3 -43 0 -62 L6 17Z", c);
  if (kind === "palm")
    return at(
      x,
      y,
      shade(
        trunk +
          many(7, (i) =>
            group(
              "translate(0 -56) rotate(" + (-100 + i * 31) + ")",
              path(
                "M0 0 Q-37 -18 -21 -48 Q-16 -35 -10 -33 L-10 -26 L-7 -29 Q3 -20 0 0",
                i % 2 ? c : "#25725b",
              ),
            ),
          ),
      ),
      s,
    );
  if (kind === "snow")
    return at(
      x,
      y,
      shade(
        trunk +
          many(3, (i) =>
            at(
              0,
              -35 * i,
              path("M-46 0 L0 -58 L46 0Z", c) +
                path(
                  "M-33 -16 L0 -58 L33 -16 L10 -23 L0 -17 L-7 -23Z",
                  "#def7ff",
                ),
              1 - i * 0.17,
            ),
          ),
      ),
      s,
    );
  return at(
    x,
    y,
    shade(
      trunk +
        ellipse(0, -67, 23, 36, c) +
        ellipse(-19, -48, 20, 25, c) +
        ellipse(18, -47, 22, 26, c) +
        path(
          "M0 -92 L0 -58 L20 -74 L2 -49 L0 -2 L-3 -44 L-23 -63 L-4 -53Z",
          "#21132d78",
        ),
    ),
    s,
  );
}
function windowPane(x, y, w, h, on = true) {
  const glass = on ? ink("light") : "#41264b";
  const frame = `M0 ${h}V${w / 2}a${w / 2} ${w / 2} 0 0 1 ${w} 0V${h}Z`;
  return at(
    x,
    y,
    (on ? ellipse(w / 2, h / 2, w * 1.55, h, ink("halo")) : "") +
      path(frame, glass, 'stroke="#6b3449" stroke-width="2.4"') +
      line(`M${w / 2} 0 V${h} M0 ${w * 0.58} H${w}`, "#883849", 1.8) +
      rect(-3, h, w + 6, 3, "#ffd99c"),
  );
}
function house(x, y, s, c, kind, style = 0) {
  const [, b, , d, e, f, g] = c,
    wall = style % 2 ? ink("face") : ink("wall"),
    roof = kind === "snow" ? "#f2faff" : kind === "palm" ? "#b3422b" : e;
  const top =
    kind === "dome" && style !== 1
      ? path(
          "M-8 -1 C-6 -40 25 -30 49 -70 C70 -30 108 -41 106 -1Z",
          ink("gold"),
        ) +
        path("M49 -70 Q11 -24 34 0 H0 Q-4 -32 49 -70", e) +
        rect(48, -88, 2, 20, g) +
        ellipse(49, -80, 4, 4, "#ffe493")
      : kind === "tower" && style === 2
        ? rect(10, -40, 70, 40, b) +
          rect(28, -68, 32, 29, e) +
          rect(42, -102, 3, 35, g) +
          many(4, (i) => rect(14, -37 + i * 9, 61, 3, g))
        : kind === "snow" || kind === "palm" || style === 2
          ? path("M-13 0 L47 -52 L114 0Z", roof) +
            path(
              "M-13 0 L47 -52 L78 -45 L145 0 H114Z",
              kind === "snow" ? "#b5deed" : f,
            ) +
            path("M2 0 L47 -39 L95 0Z", d) +
            windowPane(39, -27, 15, 25)
          : rect(7, -16, 81, 16, wall) +
            rect(1, -19, 91, 4, g) +
            many(6, (i) => rect(11 + i * 13, -13, 8, 11, e, 2));
  const awning =
    style === 1
      ? shade(
          many(8, (i) =>
            at(
              12 * i - 6,
              63,
              path("M0 0H12L3 23Q-3 31 -9 23Z", i % 2 ? "#ffbf91" : "#bc385a"),
            ),
          ),
          0,
        )
      : "";
  return at(
    x,
    y,
    shade(
      rect(0, 0, 100, 142, wall) +
        path("M100 0L133 10V142H100Z", ink("side")) +
        rect(0, 2, 100, 6, "#6c244150") +
        top +
        rect(-6, -3, 113, 6, g) +
        rect(0, 54, 102, 5, e) +
        many(3, (i) => windowPane(9 + 32 * i, 12, 17, 32, i !== style)) +
        many(2, (i) => windowPane(12 + 46 * i, 83, 27, 56)) +
        awning +
        (kind === "snow"
          ? rect(-6, -5, 113, 8, "#f5fbff", 4) +
            rect(-4, 51, 108, 7, "#ebfaff", 4)
          : "") +
        rect(110, 19, 11, 28, f, 4) +
        rect(110, 76, 11, 36, f, 4),
    ),
    s,
  );
}
function skyline(c, kind) {
  const [a, b, , d, e, f, g] = c;
  return (
    rect(0, 0, 800, 450, ink("sky")) +
    many(55, (i) =>
      star(
        (i * 169 + 22) % 800,
        (i * 83 + 14) % 278,
        i % 5 ? 1.3 : 3.6,
        "#ffefb6aa",
        4,
      ),
    ) +
    shade(
      path("M0 210 Q137 172 342 340 Q465 342 800 202 V450 H0Z", ink("hill")),
    ) +
    shade(path("M0 245 Q240 246 460 382 Q515 254 800 244V450H0Z", b)) +
    many(36, (i) =>
      at(
        i * 23 - 8,
        374 - (70 * Math.abs(i - 17)) / 17 + 16 * Math.sin(i * 41),
        rect(0, 0, 25, 140, i % 3 ? e : f) +
          many(8, (k) =>
            rect(
              3 + (k % 4) * 6,
              6 + Math.floor(k / 4) * 12,
              3,
              5,
              (k + i) % 3 ? g : a,
            ),
          ),
      ),
    ) +
    path("M0 366 Q380 320 456 410 Q560 365 800 340V450H0Z", f) +
    line("M0 405 Q340 356 442 430 Q527 410 800 397", d, 2)
  );
}
function mid(c, kind) {
  return many(2, (i) =>
    group(
      i ? "translate(800 0) scale(-1 1)" : "",
      house(170, 336 + i * 21, 0.73, c, kind, i) +
        trees(213, 352, 0.67, c[5], kind) +
        house(68, 269 + i * 22, 1, c, kind, i ? 2 : 0) +
        trees(133, 295, 0.67, c[4], kind) +
        house(-44, 229 - i * 21, 1.04, c, kind, i) +
        trees(68, 307, 1.03, c[5], kind),
    ),
  );
}
function front(c, kind) {
  return many(2, (i) =>
    group(
      i ? "translate(800 0) scale(-1 1)" : "",
      house(211, 409 - i * 14, 0.78, c, kind, i ? 1 : 2) +
        trees(240, 462, 0.78, c[4], kind) +
        house(95, 335 + i * 17, 1.14, c, kind, i ? 0 : 1) +
        trees(135, 468, 0.9, c[5], kind) +
        house(-38, 313 - 8 * i, 1.37, c, kind, i ? 1 : 0) +
        trees(5, 480, 1.08, c[5], kind) +
        trees(187, 486, 0.71, c[4], kind),
    ),
  );
}

// Each pendant is suspended from the top centre of a 160 by 240 viewBox.
function pendant(id) {
  const gold = ink("gold"),
    scarlet = ink("red"),
    cream = "#fff5b6";
  const strips = many(6, (i) =>
    path(
      `M${-28 + i * 10} 24 l8 0 l${i * 2 - 5} ${89 + ((i * 43) % 32)} l-9 -4Z`,
      i % 2 ? scarlet : gold,
    ),
  );
  const jewel = ellipse(0, 0, 8, 8, scarlet) + ellipse(0, 0, 5, 5, cream);
  const rays = many(5, (i) =>
    group(
      "rotate(" + 72 * i + ")",
      path("M0 0L-16 -22 L0 -57Z", cream) +
        path("M0 0L16 -22 L0 -57Z", gold) +
        path("M0 -15L-5 -24L0 -39L5 -24Z", "#e84d20") +
        ellipse(0, -26, 1.9, 4, cream),
    ),
  );
  const flower = (color, n) =>
    many(n, (i) =>
      group(
        "rotate(" + (360 * i) / n + ")",
        path("M0 0Q-24 -33 0 -55Q24 -33 0 0Z", color) +
          path("M0 -3V-55Q22 -32 0 -3Z", "#a6194359"),
      ),
    );
  const crescent =
    path("M17 -49A52 52 0 1 0 50 20A44 44 0 0 1 17 -49Z", gold) +
    star(19, -15, 19, cream);
  const globe =
    ellipse(0, 0, 45, 49, scarlet) +
    many(3, (i) => ellipse(0, 0, 33 - 11 * i, 48, i % 2 ? scarlet : gold)) +
    rect(-14, -56, 28, 11, gold) +
    star(0, 0, 21, cream, 6) +
    jewel;
  const tail =
    line("M0 52 Q42 79 2 102 T16 136", cream, 2) +
    many(3, (i) =>
      at(
        [11, 17, -6][i],
        72 + i * 24,
        path("M-11 -7L10 7V-7L-11 7Z", i === 1 ? "#ee4688" : gold),
      ),
    );
  const kite =
    tail +
    path("M0 -51L-53 0L0 58L53 0Z", "#ff536a") +
    path("M0 -51V0H53Z", gold) +
    path("M0 58V0H-53Z", "#66e7cf") +
    path("M0 58V0H53Z", "#7958de") +
    line("M0 -51V58 M-53 0 Q0 -31 53 0", cream, 2);
  const tassel = at(
    0,
    37,
    ellipse(0, 5, 6, 9, gold) +
      rect(-1, 12, 2, 30, cream) +
      ellipse(0, 43, 6, 7, gold) +
      path("M0 45L-10 84H10Z", gold),
  );
  const ornament = {
    diwali:
      strips +
      star(0, 0, 65, "#c93e24") +
      star(0, 0, 61, scarlet) +
      rays +
      jewel,
    christmas: tassel + globe,
    newyear: tassel + star(0, 0, 61, "#e88219") + rays + jewel,
    sankranti: kite,
    eid: tassel + crescent,
    onam:
      strips +
      flower("#ff9f14", 14) +
      group("scale(.66)", flower(cream, 10)) +
      ellipse(0, 0, 17, 17, scarlet) +
      jewel,
    holi:
      tassel +
      many(12, (i) =>
        group(
          "rotate(" + 30 * i + ")",
          path(
            "M0 0L-8 -52L19 -44Z",
            ["#f8be37", "#fb4874", "#4ed5cb", "#9963d6"][i % 4],
          ) + path("M0 0L-8 -52L6 -48Z", "#72254152"),
        ),
      ) +
      ellipse(0, 0, 13, 13, gold) +
      jewel,
  }[id];
  return at(
    80,
    80,
    ellipse(0, 0, 78, 78, ink("halo")) +
      shade(rect(-2, -95, 4, 67, gold) + ornament),
  );
}
async function render(file, w, h, content, c) {
  const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="${w * 1.5}" height="${h * 1.5}" viewBox="0 0 ${w} ${h}">${defs(...c)}${content}</svg>`;
  const { data, info } = await sharp(Buffer.from(svg))
    .ensureAlpha()
    .raw()
    .toBuffer({ resolveWithObject: true });
  // Add the same deterministic fibre pattern to both copies before compression.
  let seed = 83;
  const next = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
  for (let k = 0; k < data.length; k += 4) {
    if (!data[k + 3]) continue;
    const noise = Math.round((next() + next() - 1) * 21);
    for (let channel = k; channel < k + 3; channel++)
      data[channel] = Math.max(0, Math.min(255, data[channel] + noise));
  }
  const webp = await sharp(data, { raw: info })
    .webp({ quality: 85, alphaQuality: 93 })
    .toBuffer();
  await Promise.all(
    [web, mobile].map((dir) => writeFile(dir + file + ".webp", webp)),
  );
}
for (const { id } of themes) {
  const c = colors[id],
    kind =
      { christmas: "snow", newyear: "tower", eid: "dome", onam: "palm" }[id] ||
      "city";
  await render(id + "-sky", 800, 450, skyline(c, kind), c);
  await render(id + "-town", 800, 450, mid(c, kind), c);
  await render(id + "-street", 800, 450, front(c, kind), c);
  await render(id + "-pendant", 160, 240, pendant(id), c);
}
await render(
  "clouds",
  800,
  450,
  cloud(-63, 9, 2.3, "#ffffff42") +
    cloud(603, 4, 1.1, "#ffffff4f") +
    cloud(691, 32, 2.1, "#ffffff42") +
    cloud(63, 150, 1.11, "#ffffff32") +
    cloud(593, 141, 1.3, "#ffffff32"),
  colors.diwali,
);
