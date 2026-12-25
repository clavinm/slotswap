// Booking vocabulary and inflections attested in Bale Tulu Kalpuga and Easy Tulu.
// Translate complete tokens only. Leave the customer's original transcript untouched.
const words = new Map<string, string>();
for (const [english, forms] of [
  [
    "mangaluru",
    "kudla kuḍla kudlag kuḍlag kudlaga kudlad kudlodu ಕುಡ್ಲ ಕುಡ್ಲಗ್ ಕುಡ್ಲಡ್ ಕುಡ್ಲೊಡು",
  ],
  ["kadri", "ಕದ್ರಿ ಕದ್ರಿಡ್ kadrid"],
  ["bejai", "ಬೇಜೈ ಬಿಜೈ ಬೆಜೈ ಬಿಜೈಡ್ bejaid"],
  ["salon", "ಸಲೂನ್ ಸಲೋನ್ ಸಾಲೋನ್ ಸಾಲನ್"],
  ["haircut", "ಹೇರ್ಕಟ್ ಹೇರ್‌ಕಟ್"],
  ["badminton", "ಬ್ಯಾಡ್ಮಿಂಟನ್ ಬ್ಯಾಡ್ಮಿಂಟನ್‌ ಬ್ಯಾಡ್‌ಮಿಂಟನ್ ಬ್ಯಾಡಮಿಂಟನ್"],
  ["shuttle", "ಶಟಲ್"],
  ["court", "ಕೋರ್ಟ್ ಕೋರ್ಟು ಕೋರ್ಟ್ಸ್ ಕೋರ್ಟ್‌ಗಳು"],
  ["football", "ಫುಟ್ಬಾಲ್ ಫುಟ್‌ಬಾಲ್"],
  ["turf", "ಟರ್ಫ್ ಟರ್ಫು ಟರ್ಫ್ಸ್"],
  ["sports", "ಸ್ಪೋರ್ಟ್ಸ್"],
  ["tennis", "ಟೆನಿಸ್"],
  ["cricket", "ಕ್ರಿಕೆಟ್"],
  ["basketball", "ಬಾಸ್ಕೆಟ್‌ಬಾಲ್ ಬಾಸ್ಕೆಟ್ಬಾಲ್"],
  ["swimming", "ಸ್ವಿಮ್ಮಿಂಗ್ ಈಜು"],
  ["pool", "ಪೂಲ್"],
  ["restaurant", "ರೆಸ್ಟೋರೆಂಟ್ ರೆಸ್ಟೊರೆಂಟ್ ರೆಸ್ಟೋರೆಂಟು ರೆಸ್ಟೋರೆಂಟ್ಸ್ ರೆಸ್ಟಾರೆಂಟ್ ರೆಸ್ಟಾರಂಟ್"],
  ["meal", "vanas ವನಸ್ ವಣಸ್"],
  ["dining", "ಡೈನಿಂಗ್"],
  ["table", "ಟೇಬಲ್"],
  ["cafe", "ಕೆಫೆ ಕಫೆ"],
  ["gaming", "ಗೇಮಿಂಗ್ ಗೇಮಿಂಗು"],
  ["centre", "ಸೆಂಟರ್ ಸೆಂಟರು ಸೆಂಟರ್ಸ್"],
  ["console", "ಕನ್ಸೋಲ್ ಕನ್ಸೋಲು"],
  ["playstation", "ಪ್ಲೇಸ್ಟೇಷನ್ ಪ್ಲೇಸ್ಟೇಶನ್"],
  ["studio", "ಸ್ಟುಡಿಯೋ ಸ್ಟುಡಿಯೊ"],
  ["photo", "ಫೋಟೋ"],
  ["dance", "ಡಾನ್ಸ್"],
  ["coworking", "ಕೋವರ್ಕಿಂಗ್ ಕೋವರ್ಕಿಂಗು"],
  ["desk", "ಡೆಸ್ಕ್"],
  ["fitness", "ಫಿಟ್ನೆಸ್ ಫಿಟ್‌ನೆಸ್"],
  ["yoga", "ಯೋಗ ಯೋಗಾ"],
  ["hotel", "ಹೋಟೆಲ್ ಹೋಟೆಲು"],
  ["room", "ರೂಮ್ ರೂಮು"],
  ["gym", "ಜಿಮ್ ಜಿಮ್ಮು"],
  ["spa", "ಸ್ಪಾ"],
  ["rupees", "ರೂಪಾಯಿ ರೂಪಾಯಿಗಳು"],
  ["today", "ini inni ಇನಿ"],
  ["tomorrow", "yelle yelleh ellae elleh ಎಲ್ಲೆ ಯೆಲ್ಲೆ"],
  ["after 6 pm", "bayya baiyya bayyag ಬೈಯ್ಯ ಬೈಯ ಬೈಯಗ್"],
  ["after 6 am before 12 pm", "kaande kandae kāṇḍe ಕಾಂಡೆ"],
] as const) {
  for (const form of forms.split(" ")) words.set(form, english);
}

export function tuluBookingQuery(query: string) {
  // In a Tulu request “elle” means tomorrow, but it is also a business name.
  const hasTuluContext =
    /(?:^|[^\p{L}\p{M}])(?:y?enk[ua]?|b[oō]du|unda|kudla[g]?|bayya|baiyya|kaande|kaithaal)(?![\p{L}\p{M}])|[\u0c80-\u0cff]/u.test(
      query,
    );
  return query
    .replace(
      /^(?:y?enk[ua]?|ಎಂಕ್|ಎಂಕು|ಯೆಂಕ್)\s+(?:(?:onji|ಒಂಜಿ)\s+)?(?=.+\s+(?:b[oō]du|ಬೋಡು|unda|ಉಂಡಾ)[.!?]*$)/u,
      "",
    )
    .replace(/\s+(?:b[oō]du|ಬೋಡು|unda|ಉಂಡಾ)[.!?]*$/u, "")
    .replace(
      /(?<![\p{L}\p{M}])(?:mulpa|ಮುಲ್ಪ)\s+(?:kaithaa?l|ಕೈತಲ್|ಕೈತಾಲ್)(?![\p{L}\p{M}])/gu,
      "nearby",
    )
    .replace(/[೦-೯]/gu, (digit) => String(digit.charCodeAt(0) - 0x0ce6))
    .replace(/[\p{L}\p{M}\u200c\u200d]+/gu, (word) => {
      if (word === "elle" && hasTuluContext) return "tomorrow";
      return words.get(word.replace(/[\u200c\u200d]+$/u, "")) ?? word;
    })
    .replace(
      /(?<![\p{L}\p{M}])(?:ಕೋ[ -]ವರ್ಕಿಂಗ್|co[ -]working)(?![\p{L}\p{M}])/gu,
      "coworking",
    );
}
