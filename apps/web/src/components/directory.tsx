"use client";
import Link from "next/link";
import { useState, type CSSProperties } from "react";
import {
  Volleyball,
  Scissors,
  Gamepad2,
  Camera,
  BriefcaseBusiness,
  Dumbbell,
  Utensils,
  BedDouble,
  Search,
} from "lucide-react";
import { categoryPhotos } from "@/features/marketplace/photos";
import { Input } from "@/components/ui/input";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import {
  Dialog,
  DialogContent,
  DialogTrigger,
  DialogTitle,
  DialogDescription,
} from "@/components/ui/dialog";
const categories = [
  {
    name: "Studios",
    summary: "Photography & portraits",
    icon: Camera,
    color: "studio",
    detail: "Browse studio sessions and local photographers.",
  },
  {
    name: "Coworking",
    summary: "Shared desks & offices",
    icon: BriefcaseBusiness,
    color: "coworking",
    detail: "Explore workspaces for solo work and team sessions.",
  },
  {
    name: "Fitness",
    summary: "Training, yoga & swimming",
    icon: Dumbbell,
    color: "fitness",
    detail: "Find training sessions, yoga classes and pool time.",
  },
  {
    name: "Restaurants",
    summary: "Dining & table reservations",
    icon: Utensils,
    color: "restaurant",
    detail: "Explore restaurants and dining tables in your area.",
  },
  {
    name: "Hotels",
    summary: "Rooms & stays",
    icon: BedDouble,
    color: "hotel",
    detail: "Explore local hotels and available room bookings.",
  },
  {
    name: "Sports courts",
    summary: "Turfs, courts & pitches",
    icon: Volleyball,
    color: "court",
    detail:
      "Explore time on football turfs and badminton, tennis and pickleball courts. Each slot covers a single playing area.",
  },
  {
    name: "Salons",
    summary: "Hair, styling & grooming",
    icon: Scissors,
    color: "salon",
    detail:
      "Discover appointment times for haircuts, styling and grooming. Each opening pairs a service with an available salon resource.",
  },
  {
    name: "Gaming centres",
    summary: "Consoles & gaming stations",
    icon: Gamepad2,
    color: "gaming",
    detail:
      "Find sessions on console and PC gaming stations. Each slot covers a specific station and play time.",
  },
];
export function Directory({ names }: { names: string[] }) {
  const [query, setQuery] = useState("");
  const matches = names
    .map(
      (name) =>
        categories.find((c) => c.name === name) ?? {
          name,
          summary: "Available appointments",
          detail: "Browse available appointments in this category.",
          icon: Search,
          color: "other",
        },
    )
    .filter((c) =>
      [c.name, c.summary, c.detail]
        .join(" ")
        .toLowerCase()
        .includes(query.trim().toLowerCase()),
    );
  return (
    <section id="categories">
      <div className="directory-head">
        <h2>Explore by category</h2>
        <label className="filter">
          <Search size={17} />
          <span className="sr-only">Filter categories</span>
          <Input
            type="search"
            value={query}
            placeholder="Search"
            onChange={(e) => setQuery(e.target.value)}
          />
        </label>
      </div>
      <div className="category-grid">
        {matches.map((c) => (
          <Dialog key={c.name}>
            <Card
              className={"category category-" + c.color}
              style={
                categoryPhotos[c.name]
                  ? ({
                      "--category-photo": `url("/images/${categoryPhotos[c.name][0]}.webp")`,
                    } as CSSProperties)
                  : undefined
              }
            >
              <DialogTrigger asChild>
                <button className="category-button">
                  <span className={"category-icon " + c.color}>
                    <c.icon size={28} />
                  </span>
                  <span>
                    <strong>{c.name}</strong>
                    <small>{c.summary}</small>
                  </span>
                </button>
              </DialogTrigger>
            </Card>
            <DialogContent
              onOpenAutoFocus={(event) => {
                const browse =
                  event.currentTarget instanceof HTMLElement &&
                  event.currentTarget.querySelector("a");
                if (browse) {
                  event.preventDefault();
                  browse.focus();
                }
              }}
            >
              <DialogTitle>{c.name}</DialogTitle>
              <DialogDescription>{c.detail}</DialogDescription>
              <Link
                className="market-text"
                href={"/marketplace?category=" + encodeURIComponent(c.name)}
              >
                Browse {c.name.toLowerCase()}
              </Link>
            </DialogContent>
          </Dialog>
        ))}
      </div>
      {matches.length === 0 && (
        <div role="status" className="empty-filter">
          <p>No categories match “{query}”.</p>
          <Button variant="outline" onClick={() => setQuery("")}>
            Clear search
          </Button>
        </div>
      )}
    </section>
  );
}
