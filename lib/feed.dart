part of 'main.dart';

const destinations = [
  ('Home', Icons.home_outlined),
  ('Insights', Icons.stacked_bar_chart_rounded),
  ('Rankings', Icons.emoji_events_outlined),
  ('Devices', Icons.devices_rounded),
  ('Profile', Icons.person_outline_rounded),
];

extension _Feed on _HomeState {
  Widget pulseFace(
    String id,
    String name,
    dynamic photo,
    String sub, {
    double size = 50,
    Color tone = cyan,
  }) {
    return InkWell(
      onTap: () => id == me ? navigate(3) : social(id),
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        width: 76,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.square(
              dimension: size,
              child: FittedBox(child: portrait(name, photo)),
            ),
            const SizedBox(height: 6),
            Text(
              id == me ? 'You' : name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
            label(sub, 12, tone),
          ],
        ),
      ),
    );
  }

  Widget podium(List ids, String metric) {
    Widget place(int i) {
      final id = ids[i], person = scores[id];
      return Expanded(
        child: Column(
          children: [
            if (i == 0)
              const Icon(
                Icons.workspace_premium_rounded,
                color: amber,
                size: 30,
              )
            else
              label('#${i + 1}', 16, muted),
            const SizedBox(height: 6),
            pulseFace(
              id,
              person['name'] ?? 'Player',
              person['photo'],
              duration(person[metric]),
              size: i == 0 ? 68 : 49,
              tone: i == 0 ? amber : cyan,
            ),
            const SizedBox(height: 8),
            Container(
              height: i == 0
                  ? 28
                  : i == 1
                  ? 17
                  : 9,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(10),
                ),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    (i == 0 ? amber : cyan).withAlpha(95),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    return glass(
      Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [place(1), place(0), place(2)],
      ),
    );
  }

  Widget homeFeed() {
    final today = day(now);
    final local = log.report(today, allDevices: allDevices);
    final seconds =
        total(local) + log.phoneTotal(today, allDevices: allDevices);
    final combined = total(log.report(today)) + log.phoneTotal(today);
    final ratio = seconds / log.goal;
    final waiting = log.phone && !allDevices && seconds == 0;
    final top = rankedApps(local);
    final friends = scope == 'friends'
        ? scores.keys
              .where((key) => key != me && scores[key]['day'] == today)
              .toList()
        : [];
    final leader = top.firstOrNull;
    final leadingTime = total(local.where((r) => r.app == leader));
    final message = leader == null
        ? (seconds == 0
              ? (waiting
                    ? 'Choose apps in Shortcuts and set up both automations. Your first completed session will appear here.'
                    : 'Your day is a blank page. Give your thumbs a slow start.')
              : 'Your iPhone total is in. Open Screen Time for the app breakdown.')
        : ratio > 1
        ? '$leader took ${duration(leadingTime)}. Your daily limit left the chat ${duration(seconds - log.goal)} ago.'
        : '$leader has the lead at ${duration(leadingTime)}. You’ve got ${duration(log.goal - seconds)} left before your daily limit.';
    final hero = glass(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (log.platform == 'android' && log.trackingIssue != null)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.info_outline, color: cyan),
              title: Text(log.trackingIssue!),
              subtitle: Text(
                log.needsUsageAccess
                    ? 'Tap to allow access, then return here to sync.'
                    : 'Tap to retry.',
              ),
              onTap: () => log.needsUsageAccess
                  ? Log.channel.invokeMethod('settings')
                  : run(sync),
            ),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      DateFormat('EEE · MMM d').format(now).toUpperCase(),
                      style: const TextStyle(
                        fontFamily: 'SpaceMono',
                        fontSize: 12,
                        letterSpacing: 1,
                        color: cyan,
                      ),
                    ),
                    const SizedBox(height: 6),
                    FittedBox(
                      child: label(
                        waiting ? 'No sessions' : duration(seconds),
                        52,
                        Colors.white,
                        FontWeight.w700,
                      ),
                    ),
                    label('of ${duration(log.goal)} goal', 14, muted),
                  ],
                ),
              ),
              Orbit(
                MediaQuery.sizeOf(context).width < 380 ? 100 : 132,
                fraction: ratio,
              ),
            ],
          ),
          gap,
          Row(
            children: [
              Expanded(
                child: LinearProgressIndicator(
                  value: ratio.clamp(0, 1),
                  minHeight: 5,
                  borderRadius: BorderRadius.circular(8),
                  backgroundColor: Colors.white12,
                  color: ratio > 1 ? pink : cyan,
                ),
              ),
              const SizedBox(width: 12),
              label('${(ratio * 100).round()}%', 13, ratio > 1 ? pink : cyan),
            ],
          ),
        ],
      ),
      hero: true,
    );
    final summary = glass(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.auto_awesome_outlined, size: 17, color: cyan),
              SizedBox(width: 8),
              Text(
                'DAILY RECAP',
                style: TextStyle(
                  letterSpacing: 1.5,
                  fontFamily: 'SpaceMono',
                  color: cyan,
                  fontSize: 11,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Your day, distilled.',
            style: TextStyle(
              fontFamily: 'InstrumentSerif',
              fontSize: 34,
              height: 1.12,
            ),
          ),
          const SizedBox(height: 8),
          label(message, 15, const Color(0xffc8d4d6), FontWeight.w400),
          if (top.isNotEmpty)
            AppStrip(topApps(local, log.icons).take(5).toList()),
          TextButton.icon(
            onPressed: () => navigate(0),
            icon: const Icon(Icons.arrow_forward_rounded, size: 18),
            label: Text(
              log.phone && !allDevices ? 'View insights' : 'View app breakdown',
            ),
          ),
        ],
      ),
    );
    final feed = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        label('Social feed', 21),
        gap,
        if (friends.isEmpty) connections(),
        for (final id in friends) ...[
          InkWell(
            onTap: () => social(id),
            child: glass(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      SizedBox.square(
                        dimension: 40,
                        child: FittedBox(
                          child: portrait(
                            scores[id]['name'],
                            scores[id]['photo'],
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: label('@${scores[id]['name']}', 16)),
                      label(duration(scores[id]['seconds']), 16, cyan),
                    ],
                  ),
                  if ((scores[id]['mood'] ?? '').isNotEmpty) ...[
                    gap,
                    label(scores[id]['mood'], 14, muted),
                  ],
                  if (scores[id]['apps'] is List) AppStrip(scores[id]['apps']),
                ],
              ),
            ),
          ),
          gap,
        ],
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: label('Friend pulse', 19)),
            TextButton(onPressed: () => social(), child: const Text('See all')),
            IconButton(
              tooltip: 'Sync now',
              onPressed: () => run(sync),
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              pulseFace(me, log.name, log.photo, duration(combined)),
              for (final id in friends)
                pulseFace(
                  id,
                  scores[id]['name'],
                  scores[id]['photo'],
                  duration(scores[id]['seconds']),
                ),
              if (friends.isEmpty)
                IconButton.filledTonal(
                  onPressed: () => social(),
                  tooltip: 'Add friend',
                  icon: const Icon(Icons.person_add_alt_1_rounded),
                ),
            ],
          ),
        ),
        gap,
        LayoutBuilder(
          builder: (_, box) {
            final overview = Column(
              children: [
                DeviceSwitch(
                  all: allDevices,
                  platform: log.platform,
                  onChanged: changeScope,
                ),
                gap,
                if (log.phone && !allDevices) ...[screenHistory(), gap],
                hero,
                gap,
                summary,
              ],
            );
            return box.maxWidth >= 760
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 6, child: overview),
                      const SizedBox(width: 20),
                      Expanded(flex: 5, child: feed),
                    ],
                  )
                : Column(children: [overview, gap, feed]);
          },
        ),
      ],
    );
  }
}
