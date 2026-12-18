import 'orbit.dart';

import 'dart:math';

import 'package:flutter/material.dart';

import 'visual.dart';
import 'welcome.dart';

const night = Color(0xff0b0e14);

class Aurora extends CustomPainter {
  final double t;
  Aurora(this.t);
  @override
  void paint(Canvas c, Size s) {
    final center = Offset(s.width * .48, s.height * .47);
    final radius = min(s.width, s.height) * .34;
    c.drawCircle(
      center,
      radius * 2,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xff20b8cd),
            const Color(0xff154650),
            night.withAlpha(0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: radius * 2)),
    );
    final rng = Random(72);
    for (int i = 0; i < 90; i++) {
      final pos = Offset(
        rng.nextDouble() * s.width,
        rng.nextDouble() * s.height,
      );
      c.drawCircle(
        pos,
        .4 + rng.nextDouble(),
        Paint()..color = Colors.white.withAlpha((75 + 62 * sin(t + i)).round()),
      );
    }
    c.save();
    c.translate(center.dx, center.dy);
    c.rotate(-.42);
    for (int i = 0; i < 4; i++) {
      final rect = Rect.fromCenter(
        center: Offset.zero,
        width: radius * (2.15 + i * .38),
        height: radius * (.92 + i * .31),
      );
      c.drawOval(
        rect,
        Paint()
          ..color = Colors.white.withAlpha(40)
          ..style = PaintingStyle.stroke,
      );
      final a = t * (i.isEven ? 1 : -1) + i * 2.2;
      c.drawArc(
        rect,
        a,
        .68,
        false,
        Paint()
          ..shader = LinearGradient(colors: [mint, cyan, pink])
              .createShader(rect)
          ..strokeWidth = 2
          ..style = PaintingStyle.stroke,
      );
      c.drawCircle(
        Offset(rect.width * .5 * cos(a), rect.height * .5 * sin(a)),
        4,
        Paint()..color = colors[i],
      );
    }
    c.restore();
  }

  @override
  bool shouldRepaint(Aurora old) => t != old.t;
}

class IntroStage extends StatefulWidget {
  final int step;
  final Widget art;
  const IntroStage(this.step, this.art, {super.key});
  @override
  State<IntroStage> createState() => _IntroStageState();
}

class _IntroStageState extends State<IntroStage>
    with SingleTickerProviderStateMixin {
  late final AnimationController spin = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 2),
  )..forward();
  @override
  void dispose() {
    spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ClipRect(
    child: AnimatedBuilder(
      animation: spin,
      builder: (_, child) =>
          CustomPaint(painter: Aurora(spin.value * 2 * pi), child: child),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            top: 36,
            left: 36,
            child: Row(
              children: [
                emblem(42),
                const SizedBox(width: 12),
                label('Driftboard', 22),
              ],
            ),
          ),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 460),
            child: Container(
              key: ValueKey(widget.step),
              width: 340,
              alignment: Alignment.center,
              child: widget.step == 0 || widget.step == 3
                  ? const Orbit(300)
                  : widget.art,
            ),
          ),
          Positioned(
            bottom: 34,
            left: 36,
            right: 36,
            child: Row(
              children: [
                const Icon(Icons.lock_outline_rounded, color: mint, size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: label(
                    'Driftboard tracks foreground apps while signed in.',
                    13,
                    muted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

Widget desktopIntro(
  BuildContext context,
  int step,
  Widget art,
  List<String> content,
  void Function(int) change,
  bool waiting,
  String? error,
  VoidCallback login,
) {
  return Scaffold(
    backgroundColor: night,
    body: Row(
      children: [
        Expanded(flex: 55, child: IntroStage(step, art)),
        Expanded(
          flex: 45,
          child: Container(
            height: double.infinity,
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(color: Colors.white.withAlpha(20)),
              ),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xff142831), Color(0xff10151c), night],
              ),
            ),
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(38),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 380),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (step < 3)
                        Row(
                          children: [
                            for (var i = 0; i < 3; i++)
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 280),
                                height: 5,
                                width: step == i ? 42 : 16,
                                margin: const EdgeInsets.only(right: 6),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(8),
                                  color: i <= step ? mint : Colors.white12,
                                ),
                              ),
                            const Spacer(),
                            TextButton(
                              onPressed: () => change(3),
                              child: const Text('Skip'),
                            ),
                          ],
                        ),
                      const SizedBox(height: 38),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 350),
                        child: Column(
                          key: ValueKey(step),
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            label(
                              content[0].toUpperCase(),
                              13,
                              mint,
                              FontWeight.w800,
                            ),
                            gap,
                            Text(
                              content[1],
                              style: const TextStyle(
                                fontFamily: 'SpaceGrotesk',
                                fontSize: 48,
                                fontWeight: FontWeight.w800,
                                height: 1.04,
                                letterSpacing: -1.9,
                              ),
                            ),
                            gap,
                            Text(
                              content[2],
                              style: const TextStyle(
                                fontSize: 17,
                                height: 1.55,
                                color: muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 34),
                      if (error != null) ...[label(error, 14, pink), gap],
                      SizedBox(
                        height: 54,
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: waiting
                              ? null
                              : step == 3
                              ? login
                              : () => change(step + 1),
                          style: FilledButton.styleFrom(
                            backgroundColor: step == 3 ? Colors.white : mint,
                            foregroundColor: night,
                          ),
                          icon: Icon(
                            step == 3
                                ? Icons.open_in_new_rounded
                                : Icons.arrow_forward_rounded,
                          ),
                          label: Text(
                            waiting
                                ? 'Finish in your browser…'
                                : step == 3
                                ? 'Continue with Google'
                                : step == 2
                                ? 'Get started'
                                : 'Next',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      gap,
                      if (step > 0)
                        TextButton(
                          onPressed: waiting
                              ? null
                              : () => change(step == 3 ? 0 : step - 1),
                          child: Text(
                            step == 3 ? 'How Driftboard works' : 'Back',
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

Widget desktopHome(
  int tab,
  String name,
  String status,
  bool working,
  void Function(int) navigate,
  Widget body,
) {
  const titles = ['Insights', 'Wall of Shame', 'Devices', 'Profile', 'Home'];
  return Scaffold(
    backgroundColor: night,
    body: Row(
      children: [
        Container(
          width: 210,
          padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
          decoration: BoxDecoration(
            color: Colors.white.withAlpha(10),
            border: const Border(right: BorderSide(color: Colors.white10)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  emblem(38),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: label('Driftboard', 19),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 46),
              for (final i in const [4, 0, 1, 2, 3])
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: tab == i ? cyan.withAlpha(40) : Colors.transparent,
                    borderRadius: BorderRadius.circular(15),
                    child: ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                      onTap: () => navigate(i),
                      leading: Icon(
                        [
                          Icons.space_dashboard_rounded,
                          Icons.emoji_events_rounded,
                          Icons.devices_rounded,
                          Icons.person_outline_rounded,
                          Icons.home_outlined,
                        ][i],
                        color: i == tab ? cyan : muted,
                      ),
                      title: label(
                        [
                          'Insights',
                          'Rankings',
                          'Devices',
                          'Profile',
                          'Home',
                        ][i],
                        15,
                        i == tab ? Colors.white : muted,
                      ),
                    ),
                  ),
                ),
              const Spacer(),
              const Divider(color: Colors.white12),
              gap,
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: mint,
                    child: label(
                      name.characters.first.toUpperCase(),
                      16,
                      night,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        label(status, 11, mint),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: Container(
            decoration: const BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(-.6, -1),
                radius: 1.45,
                colors: [Color(0xff12333b), night],
              ),
            ),
            child: Column(
              children: [
                if (working) const LinearProgressIndicator(minHeight: 2),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    child: ListView(
                      key: ValueKey(tab),
                      padding: const EdgeInsets.all(30),
                      children: [label(titles[tab], 34), gap, body],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
