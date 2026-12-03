import Image from "next/image";
import { ArrowDown, Clock3, MapPin } from "lucide-react";
import { Directory } from "@/components/directory";
export default function Home() {
  return (
    <main id="main" className="wrap" tabIndex={-1}>
      <section className="hero">
        <div className="intro">
          <h1>
            Make time for
            <br />a better deal.
          </h1>
          <p>
            Find last-minute openings at sports courts, salons and gaming
            centres around Mangaluru.
          </p>
          <a className="hero-action" href="#categories">
            Explore categories <ArrowDown size={17} />
          </a>
        </div>
        <figure className="feature">
          <Image
            src="/images/tennis.webp"
            alt="A tennis player serving on a sunlit clay court"
            fill
            priority
            sizes="(max-width: 700px) 100vw, 52vw"
          />
          <figcaption>
            <span className="feature-meta">
              <Clock3 size={15} /> Example slot · 60 min
            </span>
            <strong>Evening court session</strong>
            <span className="pricing">
              ₹900 <s>₹1,500</s>
            </span>
          </figcaption>
        </figure>
      </section>
      <Directory />
      <footer>
        <span>SlotSwap</span>
        <span>
          <MapPin size={14} /> Mangaluru, Karnataka
        </span>
      </footer>
    </main>
  );
}
