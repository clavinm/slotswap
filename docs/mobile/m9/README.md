# M9 motion and performance

SlotSwap uses short feedback for selection, price changes, payment processing and confirmation. The same controls remain available with reduced motion enabled. Small photos use smaller decoded sizes, and handset banners and galleries reuse a common cache size. The checkout timer updates its own text and payment control.

## Simulator captures

- [iPhone 17 Pro motion preview](ios-motion.jpg) shows the settled slot, checkout and ticket views with default motion in the first row and reduced motion in the second.
- [iPhone 17 Pro checkout](ios-checkout.jpg) and [Pixel 6 checkout](android-checkout.jpg) show the real reservation flow with local payment simulation and reduced motion enabled. Each includes the UPI and card panels, the bill and the confirmed receipt. The test also verified that the server-issued check-in QR appears on request.

## Measurement

The Android 15 arm64 emulator ran the same Flutter profile journey at 1080×2400 physical pixels before and after the changes. Each run repeated the fixture journey three times after launch. The harness captured Flutter engine frame timings and the size of its decoded image cache after the journey. Screenshot capture ran separately.

| Metric | M8 baseline | M9 |
| --- | ---: | ---: |
| Frames sampled | 809 | 812 |
| Median build time | 0.43 ms | 0.48 ms |
| 95th-percentile build time | 1.58 ms | 1.55 ms |
| Median raster time | 16.49 ms | 4.28 ms |
| 95th-percentile raster time | 18.27 ms | 17.33 ms |
| 95th-percentile total frame span | 21.16 ms | 20.58 ms |
| Raster frames over 16.67 ms | 311 (38.4%) | 144 (17.7%) |
| Longest total frame span | 137.91 ms | 164.25 ms |
| Decoded image cache | 11.88 MiB | 13.40 MiB |

An intermediate pass retained 17.63 MiB of decoded images. Sharing handset banner and gallery sizes brought that down to 13.40 MiB, with 11 cache entries compared with four at baseline. Timing varies by run. This sample still exceeded the 16.67 ms raster budget on 144 frames and does not establish a sustained frame rate.

The hardware and workload affect these results. The sample measures the fixture navigation, scrolling and image rendering on this emulator. The live test separately exercises the existing server reservation and simulated checkout. It uses the same Flutter screens with customer data.

In a separate manual run on the same Android emulator, Flutter DevTools Performance showed a selected slow frame at 21.7 ms raster and 0.1 ms UI. DevTools classified it as raster jank. [Frame analysis](android-devtools.jpg)

[Repeat the profile journey](../../../apps/mobile/README.md#motion-and-performance)
