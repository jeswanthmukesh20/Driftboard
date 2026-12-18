import 'dart:io';

Future<String?> foreground() async {
  Future<String> run(String bin, List<String> args) async {
    final p = await Process.run(bin, args);
    if (p.exitCode != 0) {
      throw Exception('Requires X11, xdotool, xprop and xprintidle');
    }
    return p.stdout.toString().trim();
  }

  if (int.parse(await run('xprintidle', [])) > 180000) return null;
  final window = await run('xdotool', ['getactivewindow']);
  final cls = await run('xprop', ['-id', window, 'WM_CLASS']);
  return RegExp(r'"([^"]+)"$').firstMatch(cls)?.group(1);
}

Future<List<int>?> linuxIcon(String name) async {
  if (!RegExp(r'^[a-zA-Z0-9._ -]+$').hasMatch(name)) return null;
  final roots = [
    '/usr/share',
    '/usr/local/share',
    if (Platform.environment['HOME'] != null)
      '${Platform.environment['HOME']}/.local/share',
  ];
  for (final root in roots) {
    for (final id in {name, name.toLowerCase()}) {
      for (final path in [
        'icons/hicolor/48x48/apps',
        'icons/hicolor/32x32/apps',
        'pixmaps',
      ]) {
        final file = File('$root/$path/$id.png');
        if (await file.exists() && await file.length() < 12288) {
          return file.readAsBytes();
        }
      }
    }
  }
  return null;
}

Future<String> linuxStartup(bool? enable) async {
  final env = Platform.environment;
  final dir = env['XDG_CONFIG_HOME'];
  final root = dir != null && dir.startsWith('/')
      ? dir
      : '${env['HOME']!}/.config';
  final file = File('$root/autostart/dev.glassminute.driftboard.desktop');
  if (enable == false && await file.exists()) await file.delete();
  if (enable == true) {
    final path = Platform.resolvedExecutable;
    if (path.contains(RegExp(r'[\r\n]'))) return 'unavailable';
    final quoted = path
        .replaceAllMapped(RegExp(r'["\\$`]'), (m) => '\\${m[0]}')
        .replaceAll('\\', '\\\\')
        .replaceAll('%', '%%');
    await file.parent.create(recursive: true);
    await file.writeAsString(
      '[Desktop Entry]\nType=Application\nName=Driftboard\nExec="$quoted" --background\nTerminal=false\n',
    );
  }
  if (!await file.exists()) return 'disabled';
  final text = await file.readAsString();
  return text.contains('Hidden=true') ||
          text.contains('X-GNOME-Autostart-enabled=false')
      ? 'disabled'
      : 'enabled';
}
