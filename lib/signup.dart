import 'dart:math';

import 'package:flutter/material.dart';

import 'data.dart';
import 'social.dart';
import 'visual.dart';

class Signup extends StatefulWidget {
  final Log log;
  const Signup(this.log, {super.key});
  @override
  State<Signup> createState() => _SignupState();
}

class _SignupState extends State<Signup> {
  late bool friends = widget.log.identity['handle'] != null;
  bool busy = false, visited = false;
  String? error;
  final field = TextEditingController();
  final suggestions = [
    for (final base in ['quietorbit', 'scrollfox', 'mintminute'])
      '${base}_${100 + Random().nextInt(900)}',
  ];
  @override
  void dispose() {
    field.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final input = field.text.trim().toLowerCase().replaceFirst(
        RegExp('^@'),
        '',
      );
      if (!friends) {
        await widget.log.rename(input);
        if (!mounted) return;
        field.clear();
        setState(() => friends = true);
      } else {
        if (!RegExp(r'^[a-z][a-z0-9_]{2,23}$').hasMatch(input)) {
          throw Exception('Enter a username to search.');
        }
        final uid = await widget.log.cloud.value('handles/$input');
        if (uid == null) {
          throw Exception('No match. Check the username and try again.');
        }
        if (uid == widget.log.uid) {
          throw Exception('That’s you! Try a friend’s username.');
        }
        if (!mounted) return;
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => PeoplePage(widget.log, uid)),
        );
        if (mounted) {
          field.clear();
          visited = true;
        }
      }
    } catch (e) {
      error = e.toString().contains('https://')
          ? 'Check your connection and try again.'
          : e.toString().replaceFirst('Exception: ', '');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    child: Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(-.7, -.9),
            radius: 1.5,
            colors: [Color(0xff17353b), Color(0xff0b0e14)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: glass(
                  AnimatedSize(
                    duration: const Duration(milliseconds: 300),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              friends
                                  ? Icons.people_alt_rounded
                                  : Icons.alternate_email_rounded,
                              color: mint,
                              size: 38,
                            ),
                            const Spacer(),
                            label(
                              friends ? '02   /   02' : '01   /   02',
                              13,
                              mint,
                            ),
                          ],
                        ),
                        gap,
                        LinearProgressIndicator(
                          value: friends ? 1 : .5,
                          color: mint,
                          backgroundColor: Colors.white12,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        gap,
                        label(
                          friends ? 'Find your friends' : 'Pick a username',
                          30,
                        ),
                        gap,
                        label(
                          friends
                              ? 'Welcome, @${widget.log.name}. Search for a friend and open their profile to send a request.'
                              : 'This is how friends will find you. Start with a letter and use 3–24 letters, digits or underscores.',
                          15,
                          muted,
                        ),
                        gap,
                        TextField(
                          key: ValueKey(friends),
                          controller: field,
                          enabled: !busy,
                          autocorrect: false,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => submit(),
                          decoration: InputDecoration(
                            prefixText: '@',
                            hintText: friends
                                ? 'Friend’s username'
                                : 'Your username',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                          ),
                        ),
                        if (!friends) ...[
                          gap,
                          label('Try one of these', 13, mint),
                          Wrap(
                            spacing: 8,
                            children: [
                              for (final suggestion in suggestions)
                                ActionChip(
                                  label: Text(suggestion),
                                  onPressed: busy
                                      ? null
                                      : () {
                                          field.text = suggestion;
                                        },
                                ),
                            ],
                          ),
                          label(
                            'Choosing a name uses one of three changes per 30 days.',
                            12,
                            muted,
                          ),
                        ],
                        if (error != null) ...[gap, label(error!, 14, pink)],
                        gap,
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: busy ? null : submit,
                            child: Text(
                              busy
                                  ? 'Checking…'
                                  : friends
                                  ? 'Find profile'
                                  : 'Continue',
                            ),
                          ),
                        ),
                        if (friends)
                          Center(
                            child: TextButton(
                              onPressed: busy
                                  ? null
                                  : () => Navigator.pop(context),
                              child: Text(visited ? 'Done' : 'Skip for now'),
                            ),
                          ),
                      ],
                    ),
                  ),
                  hero: true,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
