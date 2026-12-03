# SlotSwap

SlotSwap is a marketplace for last-minute appointments in Mangaluru. The current milestone provides the landing page, searchable category guide, and public customer, owner and admin workspace previews. The featured court session illustrates the proposed marketplace. Booking and account data arrive in later phases.

## Run locally

Use Node 26.13.1 (see .nvmrc) and npm 11.20.0. Run these commands from the repository root. Phase 1 runs without environment variables, a database or cloud accounts.

```sh
npm ci
npm run dev
```

Open [the local app](http://localhost:3000). Use **Workspaces** to switch between the customer, business owner and platform admin previews. Use the sun/moon button to override the system theme on this browser.

## Verify

```sh
npm run lint
npm run format:check
npm run typecheck
npm run build
npx playwright install chromium
npm run test:e2e
```

The test runner starts the production build on loopback port 3478 and shuts it down after the suite. With Google Chrome already installed, use `PLAYWRIGHT_CHANNEL=chrome npm run test:e2e`. To serve the production build interactively, run `npm start`.

## Design system

The web application lives in apps/web. Global light and dark color tokens, type, breakpoints and focus treatments live in src/app/globals.css. Components under src/components/ui come from the shadcn/ui New York registry and use Radix primitives. Use the shared components and semantic tokens when extending pages. DM Sans and Barlow Condensed are bundled through Fontsource. The [tennis photograph](https://images.unsplash.com/photo-1554068865-24cecd4e34b8) is served from the local public/images directory.

See [project status](PROJECT_STATUS.md) for executed checks and known limitations, and the [roadmap](PROJECT_PLAN.md) for the next milestone.
