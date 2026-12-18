import 'orbit.dart';
import 'desktop_ui.dart';

import 'dart:math';

import 'package:flutter/material.dart';

import 'visual.dart';

Widget emblem(double size) => ClipRRect(
  borderRadius: BorderRadius.circular(size * .24),
  child: Image.asset('assets/driftboard.png', width: size, height: size),
);

class Welcome extends StatefulWidget {
  final bool introduced;
  final Future<void> Function() login;
  final Future<void> Function()? pair;
  final Future<void> Function() finish;
  const Welcome({
    required this.introduced,
    required this.login,
    this.pair,
    required this.finish,
    super.key,
  });
  @override
  State<Welcome> createState() => _WelcomeState();
}

class _WelcomeState extends State<Welcome> {
  late int step = widget.introduced ? 3 : 0;
  bool waiting = false;
  String? error;
  static const pages = [
    (
      'Meet Driftboard',
      'Where did the day go?',
      'See which apps get your attention, hour by hour. Foreground tracking starts after sign-in on supported devices with permission.',
    ),
    (
      'Your daily recap',
      'One more reel, right?',
      'Find your personal best, tag distractions and see what a week of scrolling adds up to over a year. Expect a little roasting.',
    ),
    (
      'Wall of Shame',
      'Bring your friends.',
      'Joining a group shares your totals and today’s app timeline with its members. You can hide the timeline. The global board is opt-in.',
    ),
    (
      'Driftboard',
      'Make it yours.',
      'Use the same Google account on every device. Signing in enables foreground app tracking on supported devices and syncs usage to your account. Global sharing is optional.',
    ),
  ];
  void change(int i) {
    setState(() {
      step = i;
      error = null;
    });
    if (i == 3) widget.finish();
  }

  Future<void> signIn() async {
    setState(() {
      waiting = true;
      error = null;
    });
    try {
      await widget.login();
    } catch (_) {
      if (mounted) {
        setState(
          () => error = widget.pair == null
              ? 'Google sign-in didn’t finish. Check your connection and try again.'
              : 'Sign-in didn’t finish. Check your connection and allow Google pop-ups, then try again.',
        );
      }
    } finally {
      if (mounted) setState(() => waiting = false);
    }
  }

  Widget artwork() {
    if (step == 0 || step == 3) return const Orbit(198);
    if (step == 1) {
      return glass(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: label('Daily rhythm', 16),
                  ),
                ),
                label('2h 14m', 17, mint),
              ],
            ),
            gap,
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final (i, h) in [
                  18,
                  34,
                  62,
                  27,
                  43,
                  75,
                  42,
                  17,
                  29,
                  49,
                  22,
                  11,
                ].indexed)
                  Expanded(
                    child: TweenAnimationBuilder<double>(
                      duration: Duration(milliseconds: 350 + 35 * i),
                      curve: Curves.easeOut,
                      tween: Tween(begin: 0, end: h.toDouble()),
                      builder: (_, value, _) => Container(
                        height: value,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        decoration: BoxDecoration(
                          color: i == 5 ? mint : cyan,
                          borderRadius: BorderRadius.circular(7),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
        hero: true,
      );
    }
    return glass(
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, n) in ['Maya', 'You', 'Theo'].indexed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 14,
                    backgroundColor: colors[i].withAlpha(50),
                    child: label('${i + 1}', 14, colors[i]),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: label(n, 16, i == 1 ? mint : Colors.white)),
                  label(['5h 18m', '3h 42m', '2h 15m'][i], 15, colors[i]),
                ],
              ),
            ),
        ],
      ),
      hero: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final page = pages[step];
    if (MediaQuery.sizeOf(context).width >= 820) {
      return desktopIntro(
        context,
        step,
        artwork(),
        [page.$1, page.$2, page.$3],
        change,
        waiting,
        error,
        signIn,
      );
    }
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -.56),
            radius: .95,
            colors: [Color(0xff16414b), Color(0xff10171f), Color(0xff0b0e14)],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (_, box) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight),
                child: Center(
                  child: Container(
                    width: min(454, box.maxWidth),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 26,
                      vertical: 24,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (step < 3)
                          Row(
                            children: [
                              if (step > 0)
                                IconButton(
                                  onPressed: () => change(step - 1),
                                  icon: const Icon(
                                    Icons.arrow_back_ios_new_rounded,
                                    size: 18,
                                  ),
                                )
                              else
                                emblem(34),
                              const SizedBox(width: 10),
                              Expanded(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: label('Driftboard', 17),
                                ),
                              ),
                              TextButton(
                                onPressed: () => change(3),
                                child: const Text('Skip'),
                              ),
                            ],
                          ),
                        const SizedBox(height: 32),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 400),
                          transitionBuilder: (w, a) => FadeTransition(
                            opacity: a,
                            child: ScaleTransition(
                              scale: Tween(begin: .93, end: 1.0).animate(a),
                              child: w,
                            ),
                          ),
                          child: Column(
                            key: ValueKey(step),
                            children: [
                              SizedBox(
                                height: 180,
                                child: Center(child: artwork()),
                              ),
                              const SizedBox(height: 30),
                              label(page.$1, 15, mint),
                              gap,
                              Text(
                                page.$2,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontFamily: 'SpaceGrotesk',
                                  fontSize: 36,
                                  height: 1.06,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -1.4,
                                ),
                              ),
                              gap,
                              Text(
                                page.$3,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 16,
                                  height: 1.48,
                                  color: muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 32),
                        if (step < 3) ...[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              for (int i = 0; i < 3; i++)
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 250),
                                  width: i == step ? 26 : 7,
                                  height: 7,
                                  margin: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(6),
                                    color: i == step ? mint : Colors.white24,
                                  ),
                                ),
                            ],
                          ),
                          gap,
                          SizedBox(
                            width: double.infinity,
                            height: 56,
                            child: FilledButton(
                              onPressed: () => change(step + 1),
                              style: FilledButton.styleFrom(
                                backgroundColor: mint,
                                foregroundColor: const Color(0xff10131a),
                              ),
                              child: Text(
                                step == 2 ? 'Get started' : 'Next',
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ] else ...[
                          if (error != null) ...[
                            Text(
                              error!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: pink),
                            ),
                            gap,
                          ],
                          SizedBox(
                            height: 56,
                            width: double.infinity,
                            child: FilledButton(
                              onPressed: waiting ? null : signIn,
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: Colors.black87,
                              ),
                              child: waiting
                                  ? Text(
                                      widget.pair == null
                                          ? 'Signing in with Google…'
                                          : 'Finish in your browser…',
                                    )
                                  : Text(
                                      widget.pair == null
                                          ? 'Continue with Google'
                                          : 'Link with Google',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 16,
                                      ),
                                    ),
                            ),
                          ),
                          gap,
                          if (widget.pair != null)
                            OutlinedButton.icon(
                              onPressed: waiting ? null : widget.pair,
                              icon: const Icon(Icons.qr_code_rounded),
                              label: const Text('Link with QR code'),
                            ),
                          TextButton(
                            onPressed: waiting ? null : () => change(0),
                            child: const Text('How Driftboard works'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
