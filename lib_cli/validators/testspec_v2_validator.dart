import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';
import 'testspec_validator.dart';

const _classes = {
  'android': {'phone', 'tablet_7', 'tablet_10', 'tv', 'wear'},
  'ios': {'iphone_medium', 'iphone_large', 'iphone_duo', 'ipad_13', 'apple_tv'},
};

class _Store {
  final String platform;

  /// The classes whose screenshots the store takes.
  final Set<String> takes;
  final Set<String> needs;

  /// A flavor whose devices of the platform are all of these classes needs nothing more.
  final Set<String> enoughAlone;

  /// Classes of which a flavor needs at least one.
  final Set<String> needsOneOf;
  const _Store(this.platform, this.takes, this.needs, [this.enoughAlone = const {}, this.needsOneOf = const {}]);
}

const _stores = {
  'google_play': _Store('android', {'phone', 'tablet_7', 'tablet_10', 'tv', 'wear'}, {'phone'}, {'tv', 'wear'}),
  'samsung_galaxy': _Store('android', {'phone'}, {'phone'}),
  'amazon': _Store('android', {'tablet_7', 'tablet_10', 'tv'}, {}, {'tv'}, {'tablet_7', 'tablet_10'}),
  'app_store': _Store('ios', {'iphone_medium', 'iphone_large', 'iphone_duo', 'ipad_13', 'apple_tv'},
      {'iphone_medium', 'iphone_large'}, {'apple_tv'}),
};

const _rootKeys = {'version', 'screenshots', 'run', 'stores', 'defaults', 'devices', 'flavor'};
const _screenshotKeys = {'enabled', 'locale', 'locales'};
const _fileKeys = {'driver_file', 'test_file'};
const _deviceKeys = {
  'platform',
  'class',
  'avd',
  'simulator',
  'port_number',
  'driver_file',
  'test_file',
  'phone_type',
  'flutter_command',
  'system_image',
  'device_type',
  'screen',
  'stores',
};
const _screenKeys = ['width', 'height', 'density'];
/// A file of private values and the names to take from it (REQ-TEST-00080).
const _privateKeys = {'dart_define_from_file', 'dart_define_keys'};
const _flavorKeys = {'tests', 'devices', 'stores', 'locales', 'driver_file', 'test_file', 'screenshots', ..._privateKeys};
const _reservedParameters = {'testcase_name', 'flavor', 'phone_type', 'test_locale'};

/// The settings of run.<platform> (REQ-TEST-00060).
const _runSwitches = {'headless', 'set_locale', 'wipe_data'};
const _runNumbers = {'boot_timeout', 'settle_time', 'test_timeout'};

/// A language, with an optional script and region, joined by hyphens.
final _localeForm = RegExp(r'^[a-z]{2,3}(-[A-Z][a-z]{3})?(-([A-Z]{2}|[0-9]{3}))?$');

class _Device {
  final String platform;
  final String deviceClass;
  final YamlMap entry;

  /// The stores the device gives; none means no restriction (REQ-TEST-00040).
  final List<String> stores;
  const _Device(this.platform, this.deviceClass, this.entry, [this.stores = const []]);
}

/// Checks a version 2 test spec (REQ-FCLI-00080, REQ-TEST-00010 to 00070).
class TestspecV2Validator {
  final YamlMap root;
  final String projectRoot;
  final Map<String, Set<String>> annspecFlavorKeys;

  final errors = <TestspecIssue>[];
  final warnings = <TestspecIssue>[];
  final infos = <TestspecIssue>[];

  /// Devices with a platform and a class of it, by key.
  final _devices = <String, _Device>{};

  /// A file that several devices or flavors use is reported once.
  final _reportedFiles = <String>{};

  TestspecV2Validator(this.root, this.projectRoot, this.annspecFlavorKeys);

  void validate() {
    _unknownKeys(root, _rootKeys, 'annai_app_tests');
    final screenshots = _section(root, 'screenshots', _screenshotKeys);
    final enabled = screenshots['enabled'];
    if (enabled != null && enabled is! bool) {
      _error('annai_app_tests.screenshots.enabled', 'screenshots.enabled must be true or false.',
          'Words such as yes, no, on and off are read differently by different tools.');
    }
    _checkLanguage(screenshots['locale'], 'annai_app_tests.screenshots.locale');
    _checkLocales(screenshots['locales'], 'annai_app_tests.screenshots.locales');
    if (screenshots['locales'] != null && '${screenshots['locale'] ?? ''}'.trim().isNotEmpty) {
      _error('annai_app_tests.screenshots.locale', 'screenshots.locale and screenshots.locales are both given.',
          'Remove one: screenshots.locale is the short form for one language.');
    }
    _checkRun(root['run']);
    final defaults = _section(root, 'defaults', {..._fileKeys, ..._privateKeys});
    _checkPrivateTypes(defaults, 'annai_app_tests.defaults');
    if (defaults['dart_define_from_file'] == null && defaults['dart_define_keys'] != null) {
      _unusedKeys('annai_app_tests.defaults');
    }
    final rootStores = _storeList(root['stores'], 'annai_app_tests.stores');

    final devices = root['devices'];
    final deviceNames = <String>{};
    if (devices is! YamlMap || devices.isEmpty) {
      _error('annai_app_tests.devices', 'No devices are defined.',
          'Add  devices:  with a platform, a class and an avd or simulator for each.');
    } else {
      _checkDevices(devices);
      deviceNames.addAll(devices.keys.map((k) => '$k'));
      _checkRootStores(rootStores);
    }

    final flavors = root['flavor'];
    if (flavors is! YamlMap || flavors.isEmpty) {
      _error('annai_app_tests.flavor', 'No flavors are defined.',
          'Add  flavor:  with the tests of each flavor ("" for a project without flavors).');
      return;
    }
    for (final e in flavors.entries) {
      _checkFlavor('${e.key}', e.value, deviceNames, rootStores, defaults,
          screenshotsEnabled: screenshots['enabled'] != false);
    }
  }

  void _error(String path, String message, [String? fix]) => errors.add(TestspecIssue(path, message, fix: fix));
  void _warning(String path, String message, [String? fix]) => warnings.add(TestspecIssue(path, message, fix: fix));
  void _info(String path, String message) => infos.add(TestspecIssue(path, message));

  void _unknownKeys(YamlMap map, Set<String> known, String path) {
    for (final key in map.keys) {
      if (!known.contains('$key')) {
        _warning('$path.$key', "'$key' is not a key of the test spec.", 'Known keys: ${known.join(', ')}.');
      }
    }
  }

  YamlMap _section(YamlMap parent, String name, Set<String> known) {
    final value = parent[name];
    if (value == null) return YamlMap();
    if (value is! YamlMap) {
      _warning('annai_app_tests.$name', "'$name' must be a map; it is ignored.");
      return YamlMap();
    }
    _unknownKeys(value, known, 'annai_app_tests.$name');
    return value;
  }

  /// The languages of `locales`: a list, or a map of android and ios lists (REQ-TEST-00070).
  void _checkLocales(dynamic value, String path) {
    if (value == null) return;
    const example = 'For example  locales: [en-US, ta-IN]';
    const message = "'locales' must be a list of languages, or a map of android and ios lists.";
    if (value is YamlList) {
      for (final language in value) {
        _checkLanguage(language, path);
      }
      return;
    }
    if (value is! YamlMap) {
      _error(path, message, example);
      return;
    }
    for (final e in value.entries) {
      if (!_classes.containsKey(e.key)) {
        _warning('$path.${e.key}', "'${e.key}' is not a platform; it is ignored.",
            'Platforms: ${_classes.keys.join(', ')}.');
      } else if (e.value != null && e.value is! YamlList) {
        _error('$path.${e.key}', message, example);
      } else {
        for (final language in e.value as YamlList? ?? const []) {
          _checkLanguage(language, '$path.${e.key}');
        }
      }
    }
  }

  /// A language names a store folder and is given to the devices (REQ-TEST-00010).
  void _checkLanguage(dynamic value, String path) {
    final locale = '${value ?? ''}'.trim();
    if (locale.isEmpty || _localeForm.hasMatch(locale)) return;

    final hyphenated = locale.replaceAll('_', '-');
    _error(
        path,
        "'$locale' is not a language such as en-US, ja or zh-Hans.",
        _localeForm.hasMatch(hyphenated)
            ? 'Write it as $hyphenated.'
            : 'Give a language, with an optional script and region, joined by hyphens.');
  }

  /// How the devices of each platform are run (REQ-TEST-00060).
  void _checkRun(dynamic run) {
    if (run == null) return;
    const example = 'For example  run: { android: { headless: true } }';
    if (run is! YamlMap) {
      _error('annai_app_tests.run', "'run' must be a map of platforms.", example);
      return;
    }
    for (final e in run.entries) {
      final path = 'annai_app_tests.run.${e.key}';
      if (!_classes.containsKey(e.key)) {
        _warning(path, "'${e.key}' is not a platform; it is ignored.", 'Platforms: ${_classes.keys.join(', ')}.');
        continue;
      }
      final settings = e.value;
      if (settings == null) continue;
      if (settings is! YamlMap) {
        _error(path, "'${e.key}' must be a map of settings.", example);
        continue;
      }
      _unknownKeys(settings, {..._runSwitches, ..._runNumbers}, path);
      for (final key in _runSwitches) {
        final value = settings[key];
        if (value != null && value is! bool) {
          _error('$path.$key', '$key must be true or false.');
        }
      }
      for (final key in _runNumbers) {
        final value = settings[key];
        if (value != null && (value is! int || value < 0)) {
          _error('$path.$key', '$key must be a whole number of 0 or more.');
        }
      }
    }
  }

  /// The known stores of a `stores` list, or null when none is given.
  List<String>? _storeList(dynamic value, String path) {
    if (value == null) return null;
    if (value is! YamlList) {
      _error(path, "'stores' must be a list.", 'For example  stores: [google_play]');
      return const [];
    }
    final unknown = value.map((v) => '$v').where((v) => !_stores.containsKey(v)).toList();
    if (unknown.isNotEmpty) {
      _error(path, 'Unknown store: ${unknown.join(', ')}.', 'Known stores: ${_stores.keys.join(', ')}.');
    }
    return value.map((v) => '$v').where(_stores.containsKey).toList();
  }

  void _checkDevices(YamlMap devices) {
    final portOfAvd = <String, int>{};
    final avdOfPort = <int, String>{};
    // AVD => the screen of the first device that names it, as text; 'none' without one.
    final screenOfAvd = <String, String>{};
    for (final e in devices.entries) {
      final path = 'annai_app_tests.devices.${e.key}';
      final entry = e.value is YamlMap ? e.value as YamlMap : YamlMap();
      _unknownKeys(entry, _deviceKeys, path);

      final platform = entry['platform'];
      if (!_classes.containsKey(platform)) {
        _error('$path.platform', 'platform must be android or ios.');
        continue;
      }
      final classes = _classes[platform]!;
      final deviceClass = entry['class'];
      if (!classes.contains(deviceClass)) {
        _error('$path.class', 'class must be a class of $platform.', 'One of: ${classes.join(', ')}.');
      }
      final targetKey = platform == 'android' ? 'avd' : 'simulator';
      final target = '${entry[targetKey] ?? ''}'.trim();
      if (target.isEmpty) {
        _error('$path.$targetKey', "'$targetKey' is missing.");
      }

      final rawPort = entry['port_number'];
      final port = rawPort == null ? null : int.tryParse('$rawPort');
      if (rawPort != null && port == null) {
        _error('$path.port_number', 'port_number must be a whole number.');
      } else if (port != null && platform == 'android' && target.isNotEmpty) {
        if (portOfAvd.containsKey(target) && portOfAvd[target] != port) {
          _error('$path.port_number', "AVD '$target' already has port ${portOfAvd[target]}.");
        } else if (avdOfPort.containsKey(port) && avdOfPort[port] != target) {
          _error('$path.port_number', "Port $port is already used by AVD '${avdOfPort[port]}'.");
        } else {
          portOfAvd[target] = port;
          avdOfPort[port] = target;
        }
      }

      _checkScreen(entry['screen'], '$path.screen', platform as String, target, screenOfAvd);

      final phoneType = entry['phone_type'];
      if (phoneType != null) {
        for (final type in '$phoneType'.split(',').map((t) => t.trim()).where((t) => t.isNotEmpty)) {
          if (!knownPhoneTypes.contains(type.toUpperCase())) {
            _info('$path.phone_type', "Unknown phone type '$type' — custom types are allowed but check for typos.");
          }
        }
      }

      final stores = _storeList(entry['stores'], '$path.stores') ?? const <String>[];
      for (final store in stores) {
        final rules = _stores[store]!;
        if (rules.platform != platform) {
          _warning(
              '$path.stores.$store', "'$store' is a store for ${rules.platform} devices, and this one is $platform.");
        } else if (classes.contains(deviceClass) && !rules.takes.contains(deviceClass)) {
          _warning('$path.stores.$store', "'$store' takes no screenshots of class $deviceClass.");
        }
      }

      if (classes.contains(deviceClass)) {
        _devices['${e.key}'] = _Device(platform, deviceClass as String, entry, stores);
      }
    }
  }

  /// The screen an Android emulator is created with (REQ-TEST-00020). An AVD has one screen, so the
  /// devices that name it have to agree.
  void _checkScreen(dynamic screen, String path, String platform, String avd, Map<String, String> screenOfAvd) {
    if (platform != 'android') {
      if (screen != null) {
        _warning(path, "'screen' is for Android devices; it is ignored.");
      }
      return;
    }

    var text = 'none';
    if (screen != null) {
      final map = screen is YamlMap ? screen : YamlMap();
      final values = [for (final key in _screenKeys) map[key]];
      if (!values.every((v) => v is int && v > 0)) {
        _error(path, 'screen must have width, height and density as positive whole numbers.',
            'For example  screen: { width: 2560, height: 1440, density: 320 }');
        return;
      }
      _unknownKeys(map, _screenKeys.toSet(), path);
      text = values.join(' ');
    }
    if (avd.isNotEmpty && screenOfAvd.putIfAbsent(avd, () => text) != text) {
      _error(path, "AVD '$avd' is named by devices with different screens.",
          'Give every device of the AVD the same screen, or none.');
    }
  }

  void _checkRootStores(List<String>? stores) {
    for (final store in stores ?? const <String>[]) {
      final platform = _stores[store]!.platform;
      if (!_devices.values.any((d) => d.platform == platform)) {
        _warning('annai_app_tests.stores', "'$store' needs an $platform device, and none is defined.");
      }
    }
  }

  void _checkFlavor(
    String flavor,
    dynamic value,
    Set<String> deviceNames,
    List<String>? rootStores,
    YamlMap defaults, {
    required bool screenshotsEnabled,
  }) {
    final path = 'annai_app_tests.flavor.$flavor';
    final entry = value is YamlMap ? value : YamlMap();
    _unknownKeys(entry, _flavorKeys, path);
    _checkTests(entry['tests'], '$path.tests');

    _checkLocales(entry['locales'], '$path.locales');
    _checkPrivateValues(path, entry, defaults);

    var names = <String>[];
    final listed = entry['devices'];
    if (listed != null && listed is! YamlList) {
      _error('$path.devices', "'devices' must be a list of device keys.");
    } else if (listed == null || (listed as YamlList).isEmpty) {
      names = _defaultDevices(path, entry);
    } else {
      final asked = listed.map((n) => '$n').toList();
      final unknown = asked.where((n) => !deviceNames.contains(n)).toList();
      if (unknown.isNotEmpty) {
        _error('$path.devices', 'Device not defined: ${unknown.join(', ')}.');
      }
      names = asked.where(_devices.containsKey).toList();
    }
    final devices = {for (final n in names) n: _devices[n]!};

    final flavorStores = _flavorStores(entry);
    final byClass = <String, List<String>>{};
    devices.forEach((name, d) => byClass.putIfAbsent('${d.platform} ${d.deviceClass}', () => []).add(name));
    final doubled = <String>[];
    for (final e in byClass.entries) {
      final clashing = e.value.where((name) {
        final device = devices[name]!;
        final stores = _filedStores(device, flavorStores);
        return e.value.any((other) =>
            other != name &&
            (device.platform == 'ios' || _filedStores(devices[other]!, flavorStores).any(stores.contains)));
      }).toList();
      if (clashing.length > 1) doubled.add('${clashing.join(' and ')} (${e.key.split(' ').last})');
    }
    if (doubled.isNotEmpty) {
      _error('$path.devices', 'Two devices of one class: ${doubled.join('; ')}.',
          'List one device of each class under  devices:  of the flavor, or give Android devices different  stores:.');
    }

    _checkStores(path, entry, devices, rootStores);
    _checkScreenshots(entry['screenshots'], '$path.screenshots');

    for (final platform in devices.values.map((d) => d.platform).toSet()) {
      final keys = annspecFlavorKeys[platform] ?? const <String>{};
      if (keys.isNotEmpty && !keys.contains(flavor)) {
        _warning(path, "Flavor '$flavor' is not defined in annspec.yaml ($platform).",
            "Add '$flavor' to annspec.yaml app.$platform.flavor, or remove it from anntestspec.yaml.");
      }
    }

    for (final e in devices.entries) {
      for (final key in _fileKeys) {
        if (key == 'driver_file' && !screenshotsEnabled) continue;
        _checkFile(key, path, e.key, e.value.entry, entry, defaults);
      }
    }
  }

  /// The stores of a flavor: its own, else the root's; empty without any.
  List<String> _flavorStores(YamlMap entry) {
    final given = [entry['stores'], root['stores']].whereType<YamlList>();
    return given.isEmpty ? const <String>[] : given.first.map((s) => '$s').where(_stores.containsKey).toList();
  }

  /// The stores of the flavor narrowed to those the device gives; a flavor without any is not narrowed.
  List<String> _narrowed(List<String> flavorStores, _Device device) =>
      device.stores.isEmpty ? flavorStores : flavorStores.where(device.stores.contains).toList();

  /// The Android stores the pictures of a device go to: those of the device in the flavor that take its
  /// class, Google Play's when there are none, and none when the device gives stores of the flavor's that
  /// do not take it.
  List<String> _filedStores(_Device device, List<String> flavorStores) {
    final taking =
        _narrowed(flavorStores, device).where((s) => _stores[s]!.takes.contains(device.deviceClass)).toList();
    if (taking.isNotEmpty) return taking;
    return device.stores.isNotEmpty && flavorStores.isNotEmpty ? const [] : const ['google_play'];
  }

  /// The devices of a flavor that lists none: those one of its stores takes, all without a store
  /// (REQ-TEST-00030).
  List<String> _defaultDevices(String path, YamlMap entry) {
    final given = [entry['stores'], root['stores']].whereType<YamlList>();
    final stores = given.isEmpty ? const <String>[] : given.first.map((s) => '$s').toList();
    final names = [
      for (final e in _devices.entries)
        if (stores.isEmpty ||
            _narrowed(stores, e.value).any((s) => _stores[s]?.takes.contains(e.value.deviceClass) ?? false))
          e.key,
    ];
    if (names.isEmpty && _devices.isNotEmpty) {
      _warning('$path.devices', 'The flavor runs on no device: its stores take none of them (${stores.join(', ')}).',
          'List  devices:  for the flavor, or add a device that one of its stores takes.');
    }
    return names;
  }

  void _checkTests(dynamic tests, String path) {
    if (tests is! YamlMap || tests.isEmpty) {
      _error(path, 'The flavor has no tests.', 'Add  tests:  with at least one test case.');
      return;
    }
    for (final e in tests.entries) {
      final parameters = e.value;
      if (parameters == null) continue;
      if (parameters is! YamlMap || parameters.values.any((v) => v is YamlMap || v is YamlList)) {
        _error('$path.${e.key}', 'A test case is empty or a map of single values.');
        continue;
      }
      for (final key in parameters.keys.where((k) => _reservedParameters.contains('$k'))) {
        _warning('$path.${e.key}.$key', "'$key' is ignored: the tooling sets it.");
      }
    }
  }

  void _checkStores(String path, YamlMap entry, Map<String, _Device> devices, List<String>? rootStores) {
    final own = _storeList(entry['stores'], '$path.stores');
    for (final store in own ?? rootStores ?? const <String>[]) {
      final rules = _stores[store]!;
      final classes = devices.values
          .where((d) => d.platform == rules.platform && (d.stores.isEmpty || d.stores.contains(store)))
          .map((d) => d.deviceClass)
          .toSet();
      if (classes.isEmpty) {
        // A root store applies only where the flavor has a device of its platform.
        if (own != null) {
          _error('$path.stores', "'$store' needs an ${rules.platform} device, and the flavor has none.");
        }
        continue;
      }
      final missing = [
        ...rules.needs.difference(classes),
        if (rules.needsOneOf.isNotEmpty && rules.needsOneOf.intersection(classes).isEmpty)
          rules.needsOneOf.join(' or '),
      ];
      if (missing.isNotEmpty && !rules.enoughAlone.containsAll(classes)) {
        _warning('$path.stores.$store', "'$store' needs a device of class ${missing.join(' and ')}.");
      }
      if (store == 'app_store' && classes.any((c) => c.startsWith('iphone_')) && !classes.contains('ipad_13')) {
        _info('$path.stores.$store', 'If the app runs on iPad, App Store also needs an ipad_13 device.');
      }
    }
  }

  void _checkScreenshots(dynamic screenshots, String path) {
    if (screenshots == null || screenshots is YamlList) return;
    final known = {..._classes.keys, for (final classes in _classes.values) ...classes};
    if (screenshots is YamlMap && screenshots.entries.every((e) => known.contains('${e.key}') && e.value is YamlList)) {
      return;
    }
    _error(path, "'screenshots' must be a list of names, or lists keyed by platform or class.",
        'Keys: ${known.join(', ')}.');
  }

  /// The types of the two keys at one place of the file.
  void _checkPrivateTypes(YamlMap entry, String path) {
    final file = entry['dart_define_from_file'];
    if (file != null && (file is! String || file.trim().isEmpty)) {
      _error('$path.dart_define_from_file', 'dart_define_from_file must be the path of a file.',
          'For example  dart_define_from_file: test_secrets.env');
    }
    final keys = entry['dart_define_keys'];
    if (keys != null && (keys is! YamlList || !keys.every((k) => k is String && RegExp(r'^[^\s=]+$').hasMatch(k)))) {
      _error('$path.dart_define_keys', "dart_define_keys must be a list of names without spaces or '='.",
          'For example  dart_define_keys: [test_username, test_password]');
    }
  }

  void _unusedKeys(String path) => _warning('$path.dart_define_keys', 'dart_define_keys has no file to apply to.',
      'Add  dart_define_from_file:  here or in defaults, or remove the list.');

  /// A flavor's own file takes nothing of the defaults; without one, its list replaces the default list. The
  /// file is not opened: it need not exist where the spec is checked.
  void _checkPrivateValues(String path, YamlMap entry, YamlMap defaults) {
    _checkPrivateTypes(entry, path);
    final own = entry['dart_define_from_file'];
    final file = own ?? defaults['dart_define_from_file'];
    if (file == null) {
      if (entry['dart_define_keys'] != null) _unusedKeys(path);
      return;
    }
    if (file is! String || !file.trim().endsWith('.properties')) return;

    final lists = [entry['dart_define_keys'], if (own == null) defaults['dart_define_keys']];
    // A list of the wrong type is already reported.
    if (lists.any((l) => l != null && (l is! YamlList || l.isNotEmpty))) return;
    _error('$path.dart_define_keys', 'A .properties file needs dart_define_keys.',
        'List the names to take: the file holds other things, which must not get into the app.');
  }

  /// The device comes before the flavor, and the flavor before the defaults.
  void _checkFile(
    String key,
    String flavorPath,
    String deviceName,
    YamlMap device,
    YamlMap flavor,
    YamlMap defaults,
  ) {
    final sources = {
      'annai_app_tests.devices.$deviceName.$key': device[key],
      '$flavorPath.$key': flavor[key],
      'annai_app_tests.defaults.$key': defaults[key],
    };
    for (final source in sources.entries) {
      final file = '${source.value ?? ''}'.trim();
      if (file.isEmpty) continue;
      if (!File(p.join(projectRoot, file)).existsSync() && _reportedFiles.add(source.key)) {
        _warning(source.key, '$key not found on disk: $file');
      }
      return;
    }
    _warning('$flavorPath.devices.$deviceName.$key', '$key is not set for device $deviceName.');
  }
}
