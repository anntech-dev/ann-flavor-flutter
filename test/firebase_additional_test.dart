import 'dart:io';
import 'package:test/test.dart';

// Package root is one level up from the test/ directory.
final _packageRoot = Directory.current.path.endsWith('/test')
    ? Directory.current.parent.path
    : Directory.current.path;

Future<ProcessResult> _run(Directory dir, List<String> args) => Process.run(
      'dart',
      ['run', 'ann_flutter_flavor', ...args, '--project', dir.path],
      workingDirectory: _packageRoot,
    );

void _write(Directory dir, String web, {String android = ''}) {
  File('${dir.path}/annspec.yaml').writeAsStringSync('''
enabled: true
app:
  integrations:
    firebase: true
$android  web:
    default:
      id: com.example.admin
    flavor:
      admin:
        name: "Admin"
        main_file: "lib/main.dart"
        version_name: "1.0.0"
        version_code: 100000
$web''');
}

const _projects = '''
        build_types:
          release:
            firebase:
              project_id: admin-live
              additional:
                games:
                  project_id: games-live
                  web_app_id: "1:1:web:abc"
                  service_account: keys/games.json
                love:
                  project_id: love-live
          debug:
            firebase:
              project_id: admin-test
              additional:
                games:
                  project_id: games-test
''';

String _read(Directory dir, String path) => File('${dir.path}/$path').readAsStringSync();

/// The `case '<name>':` block of `firebaseProjectOptions`.
String _case(String dart, String name) {
  final start = dart.indexOf("case '$name': return switch (buildType) {");
  expect(start, greaterThan(-1), reason: 'no case for $name');
  return dart.substring(start, dart.indexOf('};', start));
}

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('firebase_additional_test_'));
  tearDown(() => dir.deleteSync(recursive: true));

  Future<String> sync() async {
    final result = await _run(dir, ['sync', '--firebase-mode', 'script']);
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
    return _read(dir, 'lib/generated/ann_flavor.g.dart');
  }

  test('firebase.sh configures every extra project, each with its own app and account', () async {
    _write(dir, _projects);
    await sync();
    final commands = _read(dir, 'lib/generated/scripts/firebase.sh')
        .split('flutterfire configure')
        .skip(1)
        .map((c) => c.split('\nif ').first)
        .toList();
    expect(commands, hasLength(5));

    final games = commands.singleWhere((c) => c.contains('-p games-live '));
    expect(games, contains('-o lib/generated/firebase/admin_release_web_games_firebase_options.dart'));
    expect(games, contains('--web-app-id 1:1:web:abc'));
    expect(games, contains('--service-account keys/games.json'));
    expect(games, contains('--platforms=web'));

    final love = commands.singleWhere((c) => c.contains('-p love-live '));
    expect(love, isNot(contains('--web-app-id')));
    expect(love, isNot(contains('--service-account')));
    expect(commands.where((c) => c.contains('-p love-')), hasLength(1));
  });

  test('a name set for release only gives null in debug, never the release options', () async {
    _write(dir, _projects);
    final dart = await sync();
    expect(dart, contains('@override FirebaseOptions? firebaseProjectOptions('));
    expect(dart, contains("import './firebase/admin_debug_web_games_firebase_options.dart' as admindebugweb_games;"));
    expect(dart, isNot(contains('admin_debug_web_love_firebase_options.dart')));

    final love = _case(dart, 'love');
    expect(love, contains("'debug' => null,"));
    expect(love, contains("'release' => adminreleaseweb_love.DefaultFirebaseOptions.currentPlatform,"));
    final games = _case(dart, 'games');
    expect(games, contains("'debug' => admindebugweb_games.DefaultFirebaseOptions.currentPlatform,"));
    expect(games, contains("_ => adminreleaseweb_games.DefaultFirebaseOptions.currentPlatform,"));
  });

  test('extra projects without a primary one import no primary options file', () async {
    _write(dir, '''
        firebase:
          additional:
            games: { project_id: games-live }
''');
    final dart = await sync();
    expect(dart, isNot(contains('admin_release_web_firebase_options.dart')));
    expect(dart, isNot(contains('admin_debug_web_firebase_options.dart')));
    expect(dart, contains('admin_release_web_games_firebase_options.dart'));
    expect(dart, contains("case 'release': return null;"));
  });

  test('without additional nothing new is generated', () async {
    _write(dir, '''
        firebase:
          project_id: admin-live
''');
    expect(await sync(), isNot(contains('firebaseProjectOptions')));
  });

  for (final command in ['sync', 'validate']) {
    test('$command rejects a wrong additional block', () async {
      _write(dir, '''
        firebase:
          additional:
            Games: { project_id: games-live, target: Runner }
            love: { web_app_id: "1:1:web:abc" }
''', android: '''
  android:
    default:
      id: com.example.admin
      sdk: { minSdk: 24, compileSdk: 35, targetSdk: 35 }
      firebase:
        additional:
          games: { project_id: games-live }
    flavor:
      admin:
        name: "Admin"
        main_file: "lib/main.dart"
        version_name: "1.0.0"
        version_code: 100000
''');
      final result = await _run(dir, [command]);
      final output = '${result.stdout}\n${result.stderr}';
      expect(result.exitCode, isNot(0), reason: output);
      expect(output, contains('only a web platform'));
      expect(output, contains('firebase.additional.love has no project_id'));
      expect(output, contains('a name is lower case letters'));
      expect(output, contains('Unknown field "target"'));
      expect(File('${dir.path}/lib/generated/scripts/firebase.sh').existsSync(), isFalse);
    });
  }
}
