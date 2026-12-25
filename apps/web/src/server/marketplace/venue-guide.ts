import {
  normalize,
  termsFor,
  type Intent,
} from "@slotswap/domain/search/intent";
import type { Filters } from "@/features/marketplace/query";

// Public venue descriptions, checked against each operator's website on 2026-12-14.
// These records have no inventory IDs. Only partner inventory can enter checkout.
const venues = [
  {
    category: "Sports courts",
    name: "Karavali Cricket Academy",
    area: "Bunts Hostel Road",
    services: "Indoor cricket nets, turf wickets and a bowling machine",
    url: "https://www.karavalicricketacademy.com/karavali-cricket-academy-facilities.html",
  },
  {
    category: "Sports courts",
    name: "Eden Aquatic & Sports Foundation",
    area: "Kadri Hills",
    services:
      "Club facilities include tennis courts, badminton, squash and a 25-metre swimming pool",
    url: "https://www.edenclubmangalore.com/facil.html",
  },
  {
    category: "Fitness",
    name: "PsyYogshala",
    area: "GSB Colony, Pinto Lane",
    services: "Yoga studio and group practice",
    url: "https://www.psyyogshala.com/contact",
  },
  {
    category: "Sports courts",
    name: "Golden Shuttle Academy",
    area: "Kottara Chowki",
    services: "Indoor badminton courts and badminton coaching",
    url: "https://goldenshuttle.in/",
  },
  {
    category: "Sports courts",
    name: "Perfect Pass",
    area: "Hampankatta",
    services: "Floodlit football turf for five-a-side and seven-a-side games",
    url: "https://perfectpass.in/",
  },
  {
    category: "Salons",
    name: "TONI&GUY Essensuals",
    area: "Urwa",
    services: "Haircuts, styling and hair colour",
    url: "https://toniandguymangalore.com/",
  },
  {
    category: "Gaming centres",
    name: "Timezone at Fiza by Nexus",
    area: "Pandeshwar",
    services: "Arcade games, bowling and virtual reality",
    url: "https://www.timezonegames.com/en-in/party-booking/south/fiza-by-nexus-mall-mangalore/",
  },
  {
    category: "Studios",
    name: "Tiro Kiddography",
    area: "Maroli",
    services: "Photo studio for newborn, child and maternity portraits",
    url: "https://tirokiddography.com/",
  },
  {
    category: "Coworking",
    name: "Vertex Treo",
    area: "Kadri Kambla Road",
    services: "Coworking and office space",
    url: "https://bookings.vertexworkspace.com/",
  },
  {
    category: "Fitness",
    name: "One More Rep",
    area: "Mallikatte",
    services: "Gym with weight training and cardio",
    url: "https://onemorerepgym.in/contact-us/",
  },
  {
    category: "Restaurants",
    name: "Sagar Ratna at The Ocean Pearl Inn",
    area: "Bejai, Kapikad",
    services: "Vegetarian restaurant serving coastal South Indian breakfasts",
    url: "https://www.theoceanpearl.in/bejai/dining.html",
  },
  {
    category: "Hotels",
    name: "Vivanta Old Port Road",
    area: "Old Port Road",
    services: "Hotel rooms and suites",
    url: "https://www.vivantahotels.com/en-in/destination/hotels-in-mangalore",
  },
];

export function venueGuide(f: Filters, intent: Intent) {
  const keywords = intent.keywords.trim().split(/\s+/).filter(Boolean);
  if (
    f.date ||
    f.collection ||
    f.min !== undefined ||
    f.max !== undefined ||
    f.discount ||
    f.capacity ||
    f.minRating ||
    intent.day ||
    intent.nearMe ||
    intent.radiusKm !== null ||
    intent.afterMinute !== null ||
    intent.beforeMinute !== null ||
    intent.withinMinutes !== null ||
    intent.maxPricePaise !== null ||
    intent.minDiscountBps !== null ||
    intent.minimumCapacity !== null
  )
    return [];
  // The guide covers Mangaluru. A selected area outside the city shouldn't surface it.
  if (
    f.lat !== undefined &&
    f.lng !== undefined &&
    (Math.abs(f.lat - 12.87) > 0.15 || Math.abs(f.lng - 74.85) > 0.15)
  )
    return [];
  return venues.filter((venue) => {
    if (f.category && venue.category !== f.category) return false;
    const description = normalize(
      [
        venue.name,
        venue.area,
        venue.services,
        venue.category,
        "Mangaluru Mangalore",
      ].join(" "),
    );
    return keywords.every((word) =>
      termsFor(word).some((term) => description.includes(term)),
    );
  });
}
