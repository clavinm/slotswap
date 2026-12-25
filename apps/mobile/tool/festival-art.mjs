// Generate both launcher platforms and the matching in-app illustrations from one drawing.
import { mkdir, readFile, writeFile } from "node:fs/promises";
import { fileURLToPath } from "node:url";
import sharp from "sharp";

const root = fileURLToPath(new URL("../", import.meta.url));
const web = root + "../web/";
const assets = root + "assets/festivals/";
const catalogue = JSON.parse(
  await readFile(web + "src/features/festivals/catalogue.json", "utf8"),
);
const gradient = (id, colors) =>
  `<linearGradient id="${id}" x1=".2" y1="0" x2=".6" y2="1">${colors.map((color, i) => `<stop offset="${i / (colors.length - 1)}" stop-color="${color}"/>`).join("")}</linearGradient>`;
const definitions = [
  gradient("gold", ["#FFFADA", "#FFD356", "#FF9429", "#DF5518"]),
  gradient("red", ["#FF8692", "#F83B51", "#991033"]),
  gradient("green", ["#73EAAC", "#02AE88", "#03545A"]),
  gradient("blue", ["#70FAFF", "#189FEB", "#2750CE"]),
  gradient("pink", ["#FFADD5", "#F639AC", "#9E158F"]),
  gradient("porcelain", ["#FFFFFF", "#BCE7FF", "#7594D8"]),
].join("");
const circle = (x, y, r, c) =>
  `<circle cx="${x}" cy="${y}" r="${r}" fill="${c}"/>`;
const star = (x, y, s) =>
  `<path transform="translate(${x} ${y}) scale(${s})" d="M0 -21 6 -7 22 -5 10 6 13 22 0 14 -13 22 -10 6 -22 -5 -6 -7Z" fill="url(#gold)" stroke="#FFF2A6" stroke-width="2" stroke-linejoin="round"/>`;
function petals(count, radius, width, color) {
  return Array.from(
    { length: count },
    (_, i) =>
      `<path transform="rotate(${(i * 360) / count} 100 100)" fill="${color}" stroke="#FFEDAB" stroke-width="1.1" d="M100 100 Q${100 - width} ${100 - radius * 0.7} 100 ${100 - radius} Q${100 + width} ${100 - radius * 0.7} 100 100Z"/>`,
  ).join("");
}
const tree =
  `<rect x="85" y="145" width="30" height="46" rx="7" fill="url(#gold)"/>` +
  [0, 1, 2]
    .map(
      (
        i,
      ) => `<g transform="translate(${i * 12} ${-i * 23}) scale(${1 - i * 0.12})">
    <path d="M100 63 Q72 111 23 149Q10 166 40 171Q100 187 160 171Q190 166 177 149Q128 111 100 63" fill="url(#green)" stroke="#044A50" stroke-width="3"/>
    <path d="M24 151Q83 173 140 131Q79 185 24 151" fill="#D3FFF4"/>
    ${circle(58, 145, 7, "url(#red)")}${circle(139, 151, 8, "url(#gold)")}${circle(95, 158, 5, "white")}</g>`,
    )
    .join("") +
  star(100, 25, 1.02);
const crescent = `<path d="M130 15A86 86 0 1 0 184 132A72 72 0 0 1 130 15" fill="url(#gold)" stroke="#FFE9A4" stroke-width="3"/>
  <path d="M74 38Q15 108 88 165Q-2 115 74 38" fill="#FFF4AD"/>${star(136, 77, 1.3)}${star(168, 30, 0.45)}`;
const diya = `<path d="M103 5C114 52 150 51 124 98Q100 120 76 98C46 70 105 46 103 5Z" fill="url(#gold)" stroke="#FFE391" stroke-width="3"/>
  <path d="M100 49Q69 97 102 101Q129 92 100 49" fill="#FFFFDA"/>
  <path d="M10 108Q100 83 190 108Q172 188 100 188Q28 188 10 108" fill="url(#red)" stroke="#FFC755" stroke-width="4"/>
  <ellipse cx="100" cy="109" rx="89" ry="17" fill="#9A263A" stroke="#FFDC77" stroke-width="6"/>
  <ellipse cx="100" cy="111" rx="68" ry="9" fill="url(#gold)"/>
  <path d="M26 128Q52 162 72 136Q99 184 128 136Q148 162 174 128" fill="none" stroke="#FFCE58" stroke-width="6" stroke-linecap="round"/>
  ${circle(100, 144, 7, "#FFEDAE")}${circle(71, 155, 5, "#FFEDAE")}${circle(129, 155, 5, "#FFEDAE")}`;
function powder(x, y, fill) {
  return `<g transform="translate(${x} ${y})">
    <path d="M-51 0Q-37 -10 -8 -52Q0 -64 11 -49L50 0Z" fill="url(#${fill})"/>
    <path d="M-55 0H55Q44 47 0 47Q-44 47 -55 0" fill="url(#gold)" stroke="#FFEA9E" stroke-width="3"/>
    <path d="M-41 17Q0 31 41 17" fill="none" stroke="#AE392F" stroke-width="6"/>
    ${circle(-15, -28, 3, "white")}${circle(12, -17, 2, "white")}</g>`;
}
const kite = `<path d="M98 132C90 177 162 139 163 192" fill="none" stroke="#FFF4C9" stroke-width="4"/>
 <path d="M100 8L188 61L100 155L12 61Z" fill="url(#gold)" stroke="#FFF5B0" stroke-width="4"/>
 <path d="M100 8V155L12 61Z" fill="url(#red)"/>
 <path d="M12 61Q100 113 188 61L100 155Z" fill="url(#blue)"/>
 <path d="M12 61Q100 21 188 61M100 8V155" fill="none" stroke="#FFF7CD" stroke-width="3"/>
 <path d="M100 146L74 176L100 168L124 176Z" fill="url(#gold)"/>${star(146, 164, 0.46)}`;
const flower =
  petals(18, 94, 32, "url(#gold)") +
  petals(15, 71, 31, "url(#red)") +
  petals(13, 50, 27, "#FFF1C8") +
  petals(10, 36, 23, "url(#gold)") +
  circle(100, 100, 17, "url(#red)");
const art = {
  christmas: tree,
  newyear:
    star(102, 97, 3.8) +
    star(35, 35, 0.7) +
    star(158, 164, 0.64) +
    star(55, 131, 0.4),
  sankranti: kite,
  eid: crescent,
  holi:
    powder(57, 83, "pink") + powder(144, 98, "blue") + powder(90, 142, "green"),
  onam: flower,
  diwali: diya,
};
const svg = (body, extra = "") =>
  Buffer.from(
    `<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 200 200"><defs>${definitions}${extra}</defs>${body}</svg>`,
  );
await mkdir(assets, { recursive: true });
await mkdir(web + "public/festivals", { recursive: true });
await writeFile(
  assets + "catalogue.json",
  JSON.stringify(catalogue, null, 2) + "\n",
);
const android = root + "android/app/src/main/res/mipmap-xxxhdpi/";
for (const entry of catalogue) {
  const { id, sky, glow } = entry;
  const motif = art[id];
  const mark = `<path transform="translate(7 7) scale(2.55)" fill="white" d="M36 11 Q41 9 40 15 L37 27 H45 Q50 27 46 32 L29 53 Q24 56 25 49 L28 36 H19 Q15 36 18 31 Z"/>`;
  const tile = (radius) =>
    svg(
      `<rect width="200" height="200" rx="${radius}" fill="url(#sky)"/>${mark}${star(43, 52, 0.42)}${star(139, 46, 0.29)}<g transform="translate(103 94) scale(.40)">${motif}</g>`,
      gradient("sky", [glow, sky]),
    );
  const ios =
    root + "ios/Runner/Assets.xcassets/Festival_" + id + ".appiconset/";
  await mkdir(ios, { recursive: true });
  await writeFile(
    ios + "Contents.json",
    JSON.stringify(
      {
        images: [
          {
            filename: "icon.png",
            size: "1024x1024",
            idiom: "universal",
            platform: "ios",
          },
        ],
        info: { author: "xcode", version: 1 },
      },
      null,
      2,
    ) + "\n",
  );
  await sharp(tile(0))
    .removeAlpha()
    .png()
    .toFile(ios + "icon.png");
  const icon = await sharp(tile(44)).resize(192).png().toBuffer();
  await writeFile(android + "festival_" + id + ".png", icon);
  await writeFile(web + "public/festivals/" + id + "-icon.png", icon);
  const sprite = await sharp(svg(motif))
    .resize(480)
    .webp({ quality: 94 })
    .toBuffer();
  await writeFile(assets + id + ".webp", sprite);
  await writeFile(web + "public/festivals/" + id + ".webp", sprite);
}
