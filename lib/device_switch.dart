import 'package:flutter/material.dart';

import 'visual.dart';
import 'welcome.dart';

class DeviceSwitch extends StatelessWidget {
  final bool all;
  final String platform;
  final ValueChanged<bool> onChanged;
  const DeviceSwitch({
    required this.all,
    required this.platform,
    required this.onChanged,
    super.key,
  });
  @override
  Widget build(BuildContext context) {
    final phone = platform == 'android' || platform == 'iOS';
    final name = switch (platform) {
      'macOS' => 'This Mac',
      'iOS' => 'This iPhone',
      'android' => 'This phone',
      _ => 'This device',
    };
    Widget option(bool combined, String text) {
      final selected = all == combined;
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          child: InkWell(
            borderRadius: BorderRadius.circular(28),
            onTap: () => onChanged(combined),
            child: AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 240),
              style: Theme.of(context).textTheme.labelLarge!.copyWith(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : muted,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AnimatedScale(
                    scale: selected ? 1 : .87,
                    curve: Curves.easeOutBack,
                    duration: const Duration(milliseconds: 360),
                    child: combined
                        ? emblem(27)
                        : Icon(
                            phone
                                ? Icons.phone_iphone_rounded
                                : Icons.desktop_mac_rounded,
                            color: selected ? mint : muted,
                            size: 23,
                          ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: FittedBox(fit: BoxFit.scaleDown, child: Text(text)),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        height: 56,
        constraints: const BoxConstraints(maxWidth: 350),
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: Colors.black26,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: Colors.white12),
        ),
        child: Stack(
          children: [
            AnimatedAlign(
              alignment: all ? Alignment.centerRight : Alignment.centerLeft,
              duration: const Duration(milliseconds: 330),
              curve: Curves.easeOutCubic,
              child: FractionallySizedBox(
                widthFactor: .5,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: Colors.white24),
                    gradient: LinearGradient(
                      colors: all
                          ? [const Color(0xff185764), const Color(0xff153c48)]
                          : [const Color(0xff185764), const Color(0xff153c48)],
                    ),
                  ),
                ),
              ),
            ),
            Material(
              type: MaterialType.transparency,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [option(false, name), option(true, 'All devices')],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
