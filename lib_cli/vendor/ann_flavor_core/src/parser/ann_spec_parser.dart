import 'dart:io';
import 'package:yaml/yaml.dart';
import '../model/ann_spec_model.dart';

/// Single source of truth for parsing annspec.yaml.
///
/// Three entry points:
///   [parse]      — from raw YAML text (String)
///   [parseFile]  — from a file path
///   [fromMap]    — from a pre-parsed Map (e.g. in-memory UI data)
///
/// After parsing, pass the [AnnSpec] to [AnnSpecResolver.resolveAll] to obtain
/// all resolved (effective) values per flavor × build-type.
class AnnSpecParser {
  static AnnSpec parse(String yamlString) {
    final raw = loadYaml(yamlString);
    return fromMap(_asMap(raw));
  }

  static Future<AnnSpec> parseFile(String path) async {
    final content = await File(path).readAsString();
    return parse(content);
  }

  static AnnSpec fromMap(Map<String, dynamic> raw) {
    final toolingMap = _map(raw, 'tooling');
    final functionsMap = _map(raw, 'functions');
    final firebaseMap = _map(raw, 'firebase');
    final linksMap = _map(raw, 'links');
    return AnnSpec(
      app:    _parseAnnApp(_map(raw, 'app')),
      enabled:     raw['enabled'] as bool? ?? true,
      debugConfig: _parseDebugConfig(_map(raw, 'debug')),
      tooling:     toolingMap.isEmpty ? null : _parseTooling(toolingMap),
      functions:   functionsMap.isEmpty ? null : _parseFunctions(functionsMap),
      firebase:    firebaseMap.isEmpty ? null : _parseFirebase(firebaseMap),
      links:       linksMap.isEmpty ? null : _parseLinks(linksMap),
    );
  }

  static LinksConfig _parseLinks(Map<String, dynamic> m) => LinksConfig(
    serveFrom:    m['serve_from']?.toString(),
    wellKnownDir: m['well_known_dir']?.toString(),
    defaults: m.containsKey('default')
        ? (() {
            final d = _map(m, 'default');
            return LinksDefault(
              domain:  d['domain']?.toString(),
              android: d.containsKey('android') ? _parseLinksAndroid(_map(d, 'android')) : null,
              ios:     d.containsKey('ios') ? _parseLinksIos(_map(d, 'ios')) : null,
            );
          })()
        : null,
    flavors: _map(m, 'flavors').map((name, v) {
      final f = _asMap(v);
      return MapEntry(name, LinksFlavor(
        domain:      f['domain']?.toString(),
        pathPrefix:  f['path_prefix']?.toString(),
        alsoHandles: _asList<dynamic>(f['also_handles']).map((e) => e.toString()).toList(),
        android:     f.containsKey('android') ? _parseLinksAndroid(_map(f, 'android')) : null,
        ios:         f.containsKey('ios') ? _parseLinksIos(_map(f, 'ios')) : null,
      ));
    }),
  );

  static LinksAndroid _parseLinksAndroid(Map<String, dynamic> m) => LinksAndroid(
    sha256Fingerprints:      _asList<dynamic>(m['sha256_fingerprints']).map((e) => e.toString()).toList(),
    debugSha256Fingerprints: _asList<dynamic>(m['debug_sha256_fingerprints']).map((e) => e.toString()).toList(),
  );

  static LinksIos _parseLinksIos(Map<String, dynamic> m) =>
      LinksIos(teamId: m['team_id']?.toString());

  static FunctionsConfig _parseFunctions(Map<String, dynamic> m) => FunctionsConfig(
    projects: _map(m, 'projects').map((alias, v) {
      final pm = _asMap(v);
      return MapEntry(alias, FunctionsProject(
        projectId:      pm['project_id']?.toString(),
        serviceAccount: pm['service_account']?.toString(),
      ));
    }),
    codebases: _parseCodebases(_map(m, 'codebases')),
  );

  static Map<String, FunctionsCodebase> _parseCodebases(Map<String, dynamic> m) =>
      m.map((name, v) {
        final cm = _asMap(v);
        return MapEntry(name, FunctionsCodebase(
          source: cm['source']?.toString() ?? 'functions',
          params: _parseEnv(_map(cm, 'params')),
          projectParams: _map(cm, 'project_params')
              .map((alias, pv) => MapEntry(alias, _parseEnv(_asMap(pv)))),
        ));
      });

  // A child present in the YAML — even as `firestore:` or `firestore: {}` — is
  // "enabled with defaults"; an absent child is null.
  static FirebaseBlock _parseFirebase(Map<String, dynamic> m) => FirebaseBlock(
    projects: _map(m, 'projects').map((alias, v) {
      final pm = _asMap(v);
      return MapEntry(alias, FirebaseProject(
        projectId:      pm['project_id']?.toString(),
        serviceAccount: pm['service_account']?.toString(),
        storageBucket:  pm['storage_bucket']?.toString(),
      ));
    }),
    functions: m.containsKey('functions')
        ? FirebaseFunctions(codebases: _parseCodebases(_map(_map(m, 'functions'), 'codebases')))
        : null,
    rules: m.containsKey('rules') ? _parseRules(_map(m, 'rules')) : null,
  );

  static RulesConfig _parseRules(Map<String, dynamic> m) => RulesConfig(
    firestore: m.containsKey('firestore')
        ? (() {
            final fm = _map(m, 'firestore');
            return FirestoreRules(
              source:   fm['source']?.toString() ?? 'firestore.rules',
              indexes:  fm['indexes']?.toString(),
              database: fm['database']?.toString(),
            );
          })()
        : null,
    storage: m.containsKey('storage')
        ? (() {
            final sm = _map(m, 'storage');
            return StorageRules(
              source: sm['source']?.toString() ?? 'storage.rules',
              cors:   sm['cors']?.toString(),
            );
          })()
        : null,
  );

  static ToolingConfig _parseTooling(Map<String, dynamic> m) => ToolingConfig(
    gradlePlugin: m['gradle_plugin'] as String?,
    cocoapodsPlugin: m['cocoapods_plugin'] as String?,
    fastlanePlugin: m['fastlane_plugin'] as String?,
  );

  // ── AnnApp ─────────────────────────────────────────────────────────────────

  static AnnApp _parseAnnApp(Map<String, dynamic> m) => AnnApp(
    android:      m.containsKey('android')      ? _parseAndroid(_map(m, 'android'))           : null,
    ios:          m.containsKey('ios')           ? _parseIos(_map(m, 'ios'))                   : null,
    web:          m.containsKey('web')           ? _parseWeb(_map(m, 'web'))                   : null,
    windows:      m.containsKey('windows')       ? _parseWindows(_map(m, 'windows'))           : null,
    general:      m.containsKey('general')       ? _parseGeneral(_map(m, 'general'))           : null,
    integrations: m.containsKey('integrations') ? _parseIntegrations(_map(m, 'integrations')) : null,
  );

  static AnnIntegrations _parseIntegrations(Map<String, dynamic> m) => AnnIntegrations(
    fastlane: m['fastlane'] as bool? ?? false,
    melos:    m['melos']    as bool? ?? false,
    firebase: m['firebase'] as bool? ?? false,
  );

  // ── Android ────────────────────────────────────────────────────────────────

  static AndroidPlatform _parseAndroid(Map<String, dynamic> m) => AndroidPlatform(
    defaults: _parseAndroidDefault(_map(m, 'default')),
    flavors:  _parseFlavors(m, 'flavor', _parseAndroidFlavor),
  );

  static AndroidDefault _parseAndroidDefault(Map<String, dynamic> m) => AndroidDefault(
    id:          m['id'] as String?,
    name:        m['name'] as String?,
    versionName: m['version_name']?.toString(),
    versionCode: _parseInt(m['version_code']),
    mainFile:    m['main_file'] as String?,
    admob:       _parseAdmobConfig(_map(m, 'admob')),
    icon:        m['icon'] as String?,
    firebase:    m.containsKey('firebase') ? _parseFirebaseConfig(_map(m, 'firebase')) : null,
    sdk:         m.containsKey('sdk') ? _parseAndroidSdk(_map(m, 'sdk')) : null,
    credentials: m.containsKey('credentials') ? _parseAndroidCredentials(_map(m, 'credentials')) : null,
    buildTypes:  _parseBuildTypeConfigs(_map(m, 'build_types')),
    custom:      _parseCustomConfig(_map(m, 'custom')),
    dartDefines: _parseDartDefines(_map(m, 'dart_defines')),
  );

  static AndroidFlavor _parseAndroidFlavor(Map<String, dynamic> m) => AndroidFlavor(
    id:          m['id'] as String?,
    idSuffix:    (m['id_suffix'] as String?) ?? '',
    name:        m['name'] as String?,
    nameSuffix:  (m['name_suffix'] as String?) ?? '',
    versionName: m['version_name']?.toString(),
    versionCode: _parseInt(m['version_code']),
    mainFile:    m['main_file'] as String?,
    admob:       _parseAdmobConfig(_map(m, 'admob')),
    icon:        m['icon'] as String?,
    firebase:    m.containsKey('firebase') ? _parseFirebaseConfig(_map(m, 'firebase')) : null,
    stores:      m.containsKey('stores') ? _parseFlavorStores(_map(m, 'stores')) : null,
    credentials: m.containsKey('credentials') ? _parseAndroidCredentials(_map(m, 'credentials')) : null,
    buildTypes:  _parseBuildTypeConfigs(_map(m, 'build_types')),
    custom:      _parseCustomConfig(_map(m, 'custom')),
    dartDefines: _parseDartDefines(_map(m, 'dart_defines')),
  );

  static AndroidSdk _parseAndroidSdk(Map<String, dynamic> m) => AndroidSdk(
    minSdk:     _parseInt(m['minSdk']),
    compileSdk: _parseInt(m['compileSdk']),
    targetSdk:  _parseInt(m['targetSdk']),
  );

  static AndroidCredentials _parseAndroidCredentials(Map<String, dynamic> m) => AndroidCredentials(
    signing:       m.containsKey('signing')
                     ? AndroidSigning(keyFile: _map(m, 'signing')['key_file'] as String?)
                     : null,
    googlePlay:    m.containsKey('google_play')
                     ? GooglePlayCredentials(apiKey: _map(m, 'google_play')['api_key'] as String?)
                     : null,
    samsungGalaxy: m.containsKey('samsung_galaxy')
                     ? SamsungGalaxyCredentials(
                         sellerId: _map(m, 'samsung_galaxy')['seller_id'] as String?,
                         apiKey:   _map(m, 'samsung_galaxy')['api_key'] as String?,
                       )
                     : null,
    amazon:        m.containsKey('amazon')
                     ? AmazonCredentials(
                         clientId:     _map(m, 'amazon')['client_id'] as String?,
                         clientSecret: _map(m, 'amazon')['client_secret'] as String?,
                       )
                     : null,
  );

  // ── iOS ────────────────────────────────────────────────────────────────────

  static IosPlatform _parseIos(Map<String, dynamic> m) => IosPlatform(
    defaults: _parseIosDefault(_map(m, 'default')),
    flavors:  _parseFlavors(m, 'flavor', _parseIosFlavor),
  );

  static IosDefault _parseIosDefault(Map<String, dynamic> m) => IosDefault(
    id:          m['id'] as String?,
    name:        m['name'] as String?,
    versionName: m['version_name']?.toString(),
    versionCode: _parseInt(m['version_code']),
    mainFile:    m['main_file'] as String?,
    admob:       _parseAdmobConfig(_map(m, 'admob')),
    icon:        m['icon'] as String?,
    firebase:    m.containsKey('firebase') ? _parseFirebaseConfig(_map(m, 'firebase')) : null,
    credentials: m.containsKey('credentials') ? _parseIosCredentials(_map(m, 'credentials')) : null,
    buildTypes:  _parseBuildTypeConfigs(_map(m, 'build_types')),
    custom:      _parseCustomConfig(_map(m, 'custom')),
    dartDefines: _parseDartDefines(_map(m, 'dart_defines')),
    env:         _parseEnv(_map(m, 'env')),
    infoPlist:   _parseInfoPlist(m['info_plist']),
    entitlements: _parseEntitlements(m['entitlements']),
    exportOptions: _parseExportOptions(m['export_options']),
    sdk:         m.containsKey('sdk') ? _parseIosSdk(_map(m, 'sdk')) : null,
  );

  static IosSdk _parseIosSdk(Map<String, dynamic> m) => IosSdk(
    ios:          m['ios'] as String?,
    swiftVersion: m['swift_version'] as String?,
  );

  static IosFlavor _parseIosFlavor(Map<String, dynamic> m) => IosFlavor(
    id:          m['id'] as String?,
    idSuffix:    (m['id_suffix'] as String?) ?? '',
    name:        m['name'] as String?,
    nameSuffix:  (m['name_suffix'] as String?) ?? '',
    versionName: m['version_name']?.toString(),
    versionCode: _parseInt(m['version_code']),
    mainFile:    m['main_file'] as String?,
    admob:       _parseAdmobConfig(_map(m, 'admob')),
    icon:        m['icon'] as String?,
    firebase:    m.containsKey('firebase') ? _parseFirebaseConfig(_map(m, 'firebase')) : null,
    stores:      m.containsKey('stores') ? _parseFlavorStores(_map(m, 'stores')) : null,
    credentials: m.containsKey('credentials') ? _parseIosCredentials(_map(m, 'credentials')) : null,
    buildTypes:  _parseBuildTypeConfigs(_map(m, 'build_types')),
    custom:      _parseCustomConfig(_map(m, 'custom')),
    dartDefines: _parseDartDefines(_map(m, 'dart_defines')),
    env:         _parseEnv(_map(m, 'env')),
    infoPlist:   _parseInfoPlist(m['info_plist']),
    entitlements: _parseEntitlements(m['entitlements']),
    exportOptions: _parseExportOptions(m['export_options']),
  );

  // Branches on the RAW value's runtime type — must run before any _map()
  // coercion, since _map() unconditionally casts/coerces to Map and would
  // silently drop a String value entirely. A YAML value is either a String
  // (file path) or a Map (inline key -> value overrides); anything else is
  // treated as absent.
  static InfoPlistValue? _parseInfoPlist(dynamic raw) {
    if (raw == null) return null;
    if (raw is String) return InfoPlistValue.filePath(raw);
    if (raw is Map) return InfoPlistValue.inline(Map<String, dynamic>.from(raw));
    return null;
  }

  // Same branching rules as _parseInfoPlist — see its comment.
  static EntitlementsValue? _parseEntitlements(dynamic raw) {
    if (raw == null) return null;
    if (raw is String) return EntitlementsValue.filePath(raw);
    if (raw is Map) return EntitlementsValue.inline(Map<String, dynamic>.from(raw));
    return null;
  }

  // Same branching rules as _parseInfoPlist — see its comment.
  static ExportOptionsValue? _parseExportOptions(dynamic raw) {
    if (raw == null) return null;
    if (raw is String) return ExportOptionsValue.filePath(raw);
    if (raw is Map) return ExportOptionsValue.inline(Map<String, dynamic>.from(raw));
    return null;
  }

  static IosCredentials _parseIosCredentials(Map<String, dynamic> m) => IosCredentials(
    signing:  m.containsKey('signing')
                ? IosSigning(teamId: _map(m, 'signing')['team_id'] as String?)
                : null,
    appStore: m.containsKey('app_store')
                ? AppStoreCredentials(
                    apiKey: _map(m, 'app_store')['api_key'] as String?,
                  )
                : null,
  );

  // ── Web ────────────────────────────────────────────────────────────────────

  static WebPlatform _parseWeb(Map<String, dynamic> m) => WebPlatform(
    defaults: _parseWebDefault(_map(m, 'default')),
    flavors:  _parseFlavors(m, 'flavor', _parseWebFlavor),
    sites:    _parseFlavors(m, 'site', _parseWebSite),
  );

  static WebSite _parseWebSite(Map<String, dynamic> m) => WebSite(
    flavors:    _asList<dynamic>(m['flavors']).map((e) => e.toString()).toList(),
    cloudflare: _parseCloudflare(_map(m, 'cloudflare')),
    hubDir:     m['hub_dir']?.toString(),
  );

  static WebDefault _parseWebDefault(Map<String, dynamic> m) => WebDefault(
    id: m['id'] as String?, name: m['name'] as String?,
    versionName: m['version_name']?.toString(), versionCode: _parseInt(m['version_code']),
    mainFile:   m['main_file'] as String?,
    icon:       m['icon'] as String?,
    build:      _parseWebBuild(_map(m, 'build')),
    cloudflare: _parseCloudflare(_map(m, 'cloudflare')),
    firebase:   m.containsKey('firebase') ? _parseFirebaseConfig(_map(m, 'firebase')) : null,
    buildTypes: _parseBuildTypeConfigs(_map(m, 'build_types')),
    custom:     _parseCustomConfig(_map(m, 'custom')),
    dartDefines: _parseDartDefines(_map(m, 'dart_defines')),
  );

  static WebFlavor _parseWebFlavor(Map<String, dynamic> m) => WebFlavor(
    id: m['id'] as String?, idSuffix: (m['id_suffix'] as String?) ?? '',
    name: m['name'] as String?, nameSuffix: (m['name_suffix'] as String?) ?? '',
    versionName: m['version_name']?.toString(), versionCode: _parseInt(m['version_code']),
    mainFile: m['main_file'] as String?,
    icon:     m['icon'] as String?,
    baseHref: m['base_href'] as String?,
    build:    _parseWebBuild(_map(m, 'build')),
    cloudflare: _parseCloudflare(_map(m, 'cloudflare')),
    firebase:   m.containsKey('firebase') ? _parseFirebaseConfig(_map(m, 'firebase')) : null,
    buildTypes: _parseBuildTypeConfigs(_map(m, 'build_types')),
    custom:     _parseCustomConfig(_map(m, 'custom')),
    dartDefines: _parseDartDefines(_map(m, 'dart_defines')),
  );

  static WebBuild? _parseWebBuild(Map<String, dynamic> m) {
    if (m.isEmpty) return null;
    return WebBuild(
      pwaStrategy:      m['pwa_strategy']?.toString(),
      canvaskitBaseUrl: m['canvaskit_base_url']?.toString(),
    );
  }

  static CloudflareConfig? _parseCloudflare(Map<String, dynamic> m) {
    if (m.isEmpty) return null;
    return CloudflareConfig(
      projectName: m['project_name'] as String?,
      accountId:   m['account_id'] as String?,
      branch:      m['branch'] as String?,
      mode:        m['mode'] as String?,
    );
  }

  // ── Windows ────────────────────────────────────────────────────────────────

  static WindowsPlatform _parseWindows(Map<String, dynamic> m) => WindowsPlatform(
    defaults: _parseWindowsDefault(_map(m, 'default')),
    flavors:  _parseFlavors(m, 'flavor', _parseWindowsFlavor),
  );

  static WindowsDefault _parseWindowsDefault(Map<String, dynamic> m) => WindowsDefault(
    id: m['id'] as String?, name: m['name'] as String?,
    versionName: m['version_name']?.toString(), versionCode: _parseInt(m['version_code']),
    mainFile:   m['main_file'] as String?,
    firebase:   m.containsKey('firebase') ? _parseFirebaseConfig(_map(m, 'firebase')) : null,
    buildTypes: _parseBuildTypeConfigs(_map(m, 'build_types')),
    custom:     _parseCustomConfig(_map(m, 'custom')),
    dartDefines: _parseDartDefines(_map(m, 'dart_defines')),
  );

  static WindowsFlavor _parseWindowsFlavor(Map<String, dynamic> m) => WindowsFlavor(
    id: m['id'] as String?, idSuffix: (m['id_suffix'] as String?) ?? '',
    name: m['name'] as String?, nameSuffix: (m['name_suffix'] as String?) ?? '',
    versionName: m['version_name']?.toString(), versionCode: _parseInt(m['version_code']),
    mainFile: m['main_file'] as String?,
    firebase:   m.containsKey('firebase') ? _parseFirebaseConfig(_map(m, 'firebase')) : null,
    buildTypes: _parseBuildTypeConfigs(_map(m, 'build_types')),
    custom:     _parseCustomConfig(_map(m, 'custom')),
    dartDefines: _parseDartDefines(_map(m, 'dart_defines')),
  );

  // ── Shared parsers ─────────────────────────────────────────────────────────

  static AdmobConfig? _parseAdmobConfig(Map<String, dynamic> m) =>
    m.isEmpty ? null : AdmobConfig(gmsAdsId: m['gms_ads_id'] as String?);

  static CustomConfig _parseCustomConfig(Map<String, dynamic> m) {
    if (m.isEmpty) return const {};
    return m.map((groupName, groupVal) {
      final groupMap = (groupVal as Map).map<String, dynamic>(
        (k, v) => MapEntry(k as String, _normalizeCustomValue(v)),
      );
      return MapEntry(groupName, groupMap);
    });
  }

  static dynamic _normalizeCustomValue(dynamic v) {
    if (v is List) return v.map((e) => e?.toString() ?? '').toList();
    return v;
  }

  /// `env:` — a flat string key-value map, cascading the same as `custom`/
  /// `dart_defines` but with no nested groups: generic native build-setting
  /// overrides (e.g. iOS xcconfig), not the Dart-only `custom` mechanism.
  static Map<String, String> _parseEnv(Map<String, dynamic> m) =>
    m.map((k, v) => MapEntry(k, v?.toString() ?? ''));

  static const _dartDefinesActionKeys = {'compile', 'run', 'deploy'};

  /// Parses `dart_defines:` — plain string entries are the common map; the three
  /// reserved sub-keys `compile`/`run`/`deploy` (each a nested map) become the
  /// corresponding action scope. Values are coerced to strings.
  static DartDefines _parseDartDefines(Map<String, dynamic> m) {
    if (m.isEmpty) return DartDefines.empty;
    Map<String, String> stringMap(dynamic raw) {
      if (raw is! Map) return const {};
      return raw.map((k, v) => MapEntry(k.toString(), v?.toString() ?? ''));
    }
    final common = Map.fromEntries(
      m.entries.where((e) => !_dartDefinesActionKeys.contains(e.key)),
    ).map((k, v) => MapEntry(k, v?.toString() ?? ''));
    return DartDefines(
      common: common,
      compile: stringMap(m['compile']),
      run: stringMap(m['run']),
      deploy: stringMap(m['deploy']),
    );
  }

  static FirebaseConfig _parseFirebaseConfig(Map<String, dynamic> m) => FirebaseConfig(
    projectId:      m['project_id'] as String?,
    configFile:     m['config_file'] as String?,
    serviceAccount: m['service_account'] as String?,
    target:         m['target'] as String?,
    additional:     _map(m, 'additional').map((name, v) {
      final am = _asMap(v);
      return MapEntry(name, FirebaseAdditionalProject(
        projectId:      am['project_id']?.toString(),
        webAppId:       am['web_app_id']?.toString(),
        serviceAccount: am['service_account']?.toString(),
      ));
    }),
  );

  static AuthConfig _parseAuthConfig(Map<String, dynamic> m) => AuthConfig(
    clientId:         m['clientId'] as String?,
    reversedClientId: m['reversedClientId'] as String?,
    others:           Map<String, String>.from((_map(m, 'others'))),
  );

  static Map<String, BuildTypeConfig> _parseBuildTypeConfigs(Map<String, dynamic> m) =>
    m.map((k, v) {
      final vm = v is Map ? _asMap(v) : <String, dynamic>{};
      return MapEntry(k, BuildTypeConfig(
        idSuffix:               (vm['id_suffix'] as String?) ?? '',
        nameSuffix:             (vm['name_suffix'] as String?) ?? '',
        admob:                  _parseAdmobConfig(_map(vm, 'admob')),
        custom:                 _parseCustomConfig(_map(vm, 'custom')),
        firebase:               vm.containsKey('firebase') ? _parseFirebaseConfig(_map(vm, 'firebase')) : null,
        auth:                   vm.containsKey('auth')     ? _parseAuthConfig(_map(vm, 'auth'))         : null,
        minifyEnabled:          vm['minifyEnabled'] as bool?,
        shrinkResources:        vm['shrinkResources'] as bool?,
        lintCheckReleaseBuilds: vm['lintCheckReleaseBuilds'] as bool?,
        ndkVersion:             vm['ndkVersion'] as String?,
        ndkDebugSymbolLevel:    vm['ndkDebugSymbolLevel'] as String?,
        ndkAbiFilters:          _asList<String>(vm['ndkAbiFilters']),
        dartDefines:            _parseDartDefines(_map(vm, 'dart_defines')),
        env:                    _parseEnv(_map(vm, 'env')),
        infoPlist:              _parseInfoPlist(vm['info_plist']),
        entitlements:           _parseEntitlements(vm['entitlements']),
        exportOptions:          _parseExportOptions(vm['export_options']),
      ));
    });

  static FlavorStores _parseFlavorStores(Map<String, dynamic> m) => FlavorStores(
    googlePlay: m.containsKey('google_play')
      ? GooglePlayFlavorStore(priority: _parseInt(_map(m, 'google_play')['priority']))
      : null,
    samsungGalaxy: m.containsKey('samsung_galaxy')
      ? SamsungGalaxyFlavorStore(appId: _map(m, 'samsung_galaxy')['app_id']?.toString())
      : null,
    amazon: m.containsKey('amazon')
      ? AmazonFlavorStore(appId: _map(m, 'amazon')['app_id']?.toString())
      : null,
    appStore: m.containsKey('app_store')
      ? AppStoreFlavorStore(
          appleId: _map(m, 'app_store')['apple_id'] as String?,
          teamId:  _map(m, 'app_store')['team_id'] as String?,
        )
      : null,
  );

  static GeneralConfig _parseGeneral(Map<String, dynamic> m) => const GeneralConfig();

  static DebugConfig _parseDebugConfig(Map<String, dynamic> m) => DebugConfig(
    printDebug:                m['printDebug'] as bool? ?? false,
    printBuildAndFlavorInfo:   m['printBuildAndFlavorInfo'] as bool? ?? true,
    printSdkVersions:          m['printSdkVersions'] as bool? ?? true,
    printReleaseBuildTypeInfo: m['printReleaseBuildTypeInfo'] as bool? ?? false,
  );

  static Map<String, T> _parseFlavors<T>(
    Map<String, dynamic> parent,
    String key,
    T Function(Map<String, dynamic>) parse,
  ) {
    final raw = parent[key];
    if (raw is! Map) return const {};
    return _asMap(raw).map((k, v) => MapEntry(k, parse(v is Map ? _asMap(v) : {})));
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  static Map<String, dynamic> _map(Map<String, dynamic> m, String key) {
    final v = m[key];
    if (v is Map) return _asMap(v);
    return const {};
  }

  static Map<String, dynamic> _asMap(dynamic v) {
    if (v is Map<String, dynamic>) return v;
    if (v is YamlMap) return v.toMap();
    if (v is Map) return v.map((k, val) => MapEntry(k.toString(), val));
    return const {};
  }

  static int? _parseInt(dynamic v) {
    if (v is int) return v;
    if (v is String) return int.tryParse(v);
    return null;
  }

  static List<T> _asList<T>(dynamic v) {
    if (v is List) return v.whereType<T>().toList();
    return const [];
  }
}

extension on YamlMap {
  Map<String, dynamic> toMap() =>
    Map.fromEntries(entries.map((e) => MapEntry(e.key.toString(), e.value)));
}
