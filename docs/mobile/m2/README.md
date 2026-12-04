# M2 simulator verification

[Booking flow](booking-flow.jpg) captures the six existing preview screens after the switch to GoRouter. Venue and checkout data in the flow come from local fixtures.

[Connection diagnostics on iOS](ios-connection.jpg) and [connection diagnostics on Android](android-connection.jpg) show the app reading the existing local SlotSwap health endpoint through the configured Dio client. The iPhone drive also reopened the sample ticket and verified a native secure-storage fixture round trip. The Android emulator showed both dependencies connected and returned to Home with system Back.
