import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../shared/design.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onDone});
  final VoidCallback onDone;

  @override
  State<OnboardingScreen> createState() => _OnboardingState();
}

class _OnboardingState extends State<OnboardingScreen> {
  final controller = PageController();
  int page = 0;

  static const slides = [
    (
      'football',
      'Find your next local plan.',
      'From five-a-side games to a fresh haircut, find an opening near you.',
    ),
    (
      'salon-wash',
      'Same places. Better prices.',
      'Pick up last-minute deals when local venues have time to spare.',
    ),
    (
      'gaming-desk',
      'Grab the slot. Go enjoy it.',
      'Choose a time, see the price and get your ticket in one place.',
    ),
  ];

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: Theme.of(context).brightness == Brightness.dark
        ? SystemUiOverlayStyle.light
        : SystemUiOverlayStyle.dark,
    child: Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 12, 5),
              child: Row(
                children: [
                  Wordmark(
                    light: Theme.of(context).brightness == Brightness.dark,
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: widget.onDone,
                    child: Text(
                      'Skip',
                      style: type(
                        14,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: controller,
                itemCount: slides.length,
                onPageChanged: (index) => setState(() => page = index),
                itemBuilder: (context, index) {
                  final (photo, title, description) = slides[index];
                  return ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: AspectRatio(
                          aspectRatio: 1.1,
                          child: Photo(photo),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        title,
                        style: type(
                          37,
                          weight: 800,
                          height: 1.03,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        description,
                        style: type(
                          15,
                          weight: 650,
                          height: 1.4,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
              child: Row(
                children: [
                  Semantics(
                    label: 'Page ${page + 1} of ${slides.length}',
                    child: Row(
                      children: [
                        for (var i = 0; i < slides.length; i++)
                          AnimatedContainer(
                            duration: MediaQuery.disableAnimationsOf(context)
                                ? Duration.zero
                                : const Duration(milliseconds: 160),
                            width: i == page ? 21 : 7,
                            height: 7,
                            margin: const EdgeInsets.only(right: 5),
                            decoration: BoxDecoration(
                              color: i == page
                                  ? Theme.of(context).colorScheme.primary
                                  : Theme.of(context)
                                        .colorScheme
                                        .outlineVariant,
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  PrimaryAction(
                    page == slides.length - 1 ? 'Get started' : 'Continue',
                    onPressed: () {
                      if (page == slides.length - 1) {
                        widget.onDone();
                      } else if (MediaQuery.disableAnimationsOf(context)) {
                        controller.jumpToPage(page + 1);
                      } else {
                        controller.nextPage(
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeOutCubic,
                        );
                      }
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
