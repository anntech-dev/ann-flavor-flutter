import '../model/ann_spec_model.dart';
import 'firebase_resolver.dart';
import 'id_name_resolver.dart';
import 'links_resolver.dart';

/// High-level resolver. Takes a parsed [AnnSpec] and returns all effective
/// (resolved) values for every flavor × build-type combination.
///
/// Usage patterns:
///
///   // From YAML (batch — all platforms, all build types)
///   final spec = AnnSpecParser.parse(yamlString);
///   final resolved = AnnSpecResolver.resolveAll(spec);
///
///   // From in-memory model (e.g. live UI data before saving to YAML)
///   final output = AnnSpecResolver.resolveAndroidFlavor(flavor, defaults, 'debug');
class AnnSpecResolver {
  /// Merged view of `firebase:` and the deprecated top-level `functions:`
  /// (REQ-RULE-00090).
  static ResolvedFirebase resolveFirebaseBlock(AnnSpec spec) => FirebaseResolver.resolve(spec);

  /// The resolved `links:` block with its validation errors (REQ-LINK-00020, -00070).
  static ResolvedLinks resolveLinks(AnnSpec spec) => LinksResolver.resolve(spec);

  static const standardBuildTypes = ['debug', 'release', 'profile'];

  // ── Entry points ────────────────────────────────────────────────────────────

  static ResolvedSpec resolveAll(
    AnnSpec spec, {
    List<String> buildTypes = standardBuildTypes,
  }) =>
    ResolvedSpec(
      android: spec.app.android != null ? resolveAndroid(spec.app.android!, buildTypes: buildTypes) : const {},
      ios:     spec.app.ios     != null ? resolveIos(spec.app.ios!,         buildTypes: buildTypes) : const {},
      web:     spec.app.web     != null ? resolveWeb(spec.app.web!,         buildTypes: buildTypes) : const {},
      windows: spec.app.windows != null ? resolveWindows(spec.app.windows!, buildTypes: buildTypes) : const {},
    );

  static Map<String, ResolvedFlavor> resolveAndroid(
    AndroidPlatform platform, {
    List<String> buildTypes = standardBuildTypes,
  }) =>
    platform.flavors.map((name, flavor) => MapEntry(
      name,
      ResolvedFlavor(
        flavorName:  name,
        byBuildType: {for (final bt in buildTypes) bt: resolveAndroidFlavor(flavor, platform.defaults, bt)},
      ),
    ));

  static Map<String, ResolvedFlavor> resolveIos(
    IosPlatform platform, {
    List<String> buildTypes = standardBuildTypes,
  }) =>
    platform.flavors.map((name, flavor) => MapEntry(
      name,
      ResolvedFlavor(
        flavorName:  name,
        byBuildType: {for (final bt in buildTypes) bt: resolveIosFlavor(flavor, platform.defaults, bt)},
      ),
    ));

  static Map<String, ResolvedFlavor> resolveWeb(
    WebPlatform platform, {
    List<String> buildTypes = standardBuildTypes,
  }) =>
    platform.flavors.map((name, flavor) => MapEntry(
      name,
      ResolvedFlavor(
        flavorName:  name,
        byBuildType: {for (final bt in buildTypes) bt: resolveWebFlavor(flavor, platform.defaults, bt)},
      ),
    ));

  static Map<String, ResolvedFlavor> resolveWindows(
    WindowsPlatform platform, {
    List<String> buildTypes = standardBuildTypes,
  }) =>
    platform.flavors.map((name, flavor) => MapEntry(
      name,
      ResolvedFlavor(
        flavorName:  name,
        byBuildType: {for (final bt in buildTypes) bt: resolveWindowsFlavor(flavor, platform.defaults, bt)},
      ),
    ));

  // ── Per-flavor resolvers (callable directly from UI / in-memory data) ───────

  static ResolvedBuildOutput resolveAndroidFlavor(
    AndroidFlavor flavor,
    AndroidDefault defaults,
    String buildType,
  ) {
    final bt = _effectiveBtConfig(
      flavor.buildTypes, defaults.buildTypes, buildType,
      flavorFirebase: flavor.firebase,
      defaultFirebase: defaults.firebase,
    );
    return ResolvedBuildOutput(
      flavorName:           '',
      buildType:            buildType,
      effectiveId:          IdNameResolver.resolveId(
        flavor.id ?? defaults.id ?? '', flavor.idSuffix, bt.idSuffix,
      ),
      effectiveName:        IdNameResolver.resolveName(
        flavor.name ?? defaults.name ?? '', flavor.nameSuffix, bt.nameSuffix,
      ),
      effectiveVersionName: flavor.versionName ?? defaults.versionName ?? '',
      effectiveVersionCode: flavor.versionCode ?? defaults.versionCode,
      effectiveMainFile:    flavor.mainFile ?? defaults.mainFile,
      effectiveFirebase:    bt.firebase,
      effectiveAuth:        bt.auth,
      effectiveGmsAdsId:    bt.admob?.gmsAdsId ?? flavor.admob?.gmsAdsId ?? defaults.admob?.gmsAdsId,
      effectiveIcon:        flavor.icon ?? defaults.icon,
      effectiveCustom:      _resolveCustom(
        defaultCustom:    defaults.custom,
        defaultBtCustom:  defaults.buildTypes[buildType]?.custom ?? const {},
        flavorCustom:     flavor.custom,
        flavorBtCustom:   flavor.buildTypes[buildType]?.custom ?? const {},
      ),
      effectiveDartDefines: _resolveDartDefines(
        defaultDefines:   defaults.dartDefines,
        defaultBtDefines: defaults.buildTypes[buildType]?.dartDefines ?? DartDefines.empty,
        flavorDefines:    flavor.dartDefines,
        flavorBtDefines:  flavor.buildTypes[buildType]?.dartDefines ?? DartDefines.empty,
      ),
    );
  }

  static ResolvedBuildOutput resolveIosFlavor(
    IosFlavor flavor,
    IosDefault defaults,
    String buildType,
  ) {
    final bt = _effectiveBtConfig(
      flavor.buildTypes, defaults.buildTypes, buildType,
      flavorFirebase: flavor.firebase,
      defaultFirebase: defaults.firebase,
    );
    return ResolvedBuildOutput(
      flavorName:           '',
      buildType:            buildType,
      effectiveId:          IdNameResolver.resolveId(flavor.id ?? defaults.id ?? '', flavor.idSuffix, bt.idSuffix),
      effectiveName:        IdNameResolver.resolveName(flavor.name ?? defaults.name ?? '', flavor.nameSuffix, bt.nameSuffix),
      effectiveVersionName: flavor.versionName ?? defaults.versionName ?? '',
      effectiveVersionCode: flavor.versionCode ?? defaults.versionCode,
      effectiveMainFile:    flavor.mainFile ?? defaults.mainFile,
      effectiveFirebase:    bt.firebase,
      effectiveAuth:        bt.auth,
      effectiveGmsAdsId:    bt.admob?.gmsAdsId ?? flavor.admob?.gmsAdsId ?? defaults.admob?.gmsAdsId,
      effectiveIcon:        flavor.icon ?? defaults.icon,
      effectiveCustom:      _resolveCustom(
        defaultCustom:    defaults.custom,
        defaultBtCustom:  defaults.buildTypes[buildType]?.custom ?? const {},
        flavorCustom:     flavor.custom,
        flavorBtCustom:   flavor.buildTypes[buildType]?.custom ?? const {},
      ),
      effectiveDartDefines: _resolveDartDefines(
        defaultDefines:   defaults.dartDefines,
        defaultBtDefines: defaults.buildTypes[buildType]?.dartDefines ?? DartDefines.empty,
        flavorDefines:    flavor.dartDefines,
        flavorBtDefines:  flavor.buildTypes[buildType]?.dartDefines ?? DartDefines.empty,
      ),
      effectiveEnv: _mergeDefinesMap(
        defaults.env, defaults.buildTypes[buildType]?.env ?? const {},
        flavor.env, flavor.buildTypes[buildType]?.env ?? const {},
      ),
      // Whole-value most-specific-wins — unlike firebase's per-field merge
      // (via _effectiveBtConfig), info_plist's value (an arbitrary map, or a
      // file-path string) has no fixed sub-fields to merge independently, so
      // a more specific level's value replaces a less specific one entirely
      // rather than being merged key-by-key here (per-key content merging
      // across levels happens later, in the consuming plugin, not the core).
      effectiveInfoPlist: flavor.buildTypes[buildType]?.infoPlist
          ?? flavor.infoPlist
          ?? defaults.buildTypes[buildType]?.infoPlist
          ?? defaults.infoPlist,
      // Same whole-value most-specific-wins rule as effectiveInfoPlist above.
      effectiveEntitlements: flavor.buildTypes[buildType]?.entitlements
          ?? flavor.entitlements
          ?? defaults.buildTypes[buildType]?.entitlements
          ?? defaults.entitlements,
      // Same whole-value most-specific-wins rule as effectiveInfoPlist above.
      effectiveExportOptions: flavor.buildTypes[buildType]?.exportOptions
          ?? flavor.exportOptions
          ?? defaults.buildTypes[buildType]?.exportOptions
          ?? defaults.exportOptions,
    );
  }

  /// The path a web flavor is served from: its `base_href`, or `/` when it sets none (REQ-WEB-00030).
  static String resolveWebBaseHref(WebFlavor flavor) => flavor.baseHref ?? '/';

  /// The first rule [value] breaks (REQ-WEB-00020), or null when it is valid or not set.
  /// The messages are the same in the Kotlin and Ruby cores (shared fixtures).
  static String? webBaseHrefProblem(String? value) {
    if (value == null) return null;
    if (value.isEmpty) return 'must not be empty';
    if (value.contains('://')) return 'must be a path such as /banking/, not a full address';
    if (!value.startsWith('/')) return 'must start with "/"';
    if (!value.endsWith('/')) return 'must end with "/"';
    if (value.contains('//')) return 'must not contain "//"';
    if (RegExp(r'[ \t\r\n\\?#]').hasMatch(value)) {
      return 'must not contain spaces, backslashes, "?" or "#"';
    }
    if (value.split('/').any((s) => s == '.' || s == '..')) {
      return 'must not contain "." or ".." segments';
    }
    return null;
  }

  /// The build options of a web flavor after the cascade flavor → default (REQ-WEB-00110). A field
  /// that neither level sets is null. The values are returned as written, not validated.
  static WebBuild resolveWebBuildOptions(WebFlavor flavor, WebDefault defaults) => WebBuild(
        pwaStrategy: flavor.build?.pwaStrategy ?? defaults.build?.pwaStrategy,
        canvaskitBaseUrl: flavor.build?.canvaskitBaseUrl ?? defaults.build?.canvaskitBaseUrl,
      );

  /// The rule a `pwa_strategy` value breaks (REQ-WEB-00090), or null when it is valid or not set.
  /// The messages are the same in the Kotlin and Ruby cores (shared fixtures).
  static String? webPwaStrategyProblem(String? value) {
    if (value == null) return null;
    return value == 'none' || value == 'offline-first' ? null : 'must be "none" or "offline-first"';
  }

  /// The first rule a `canvaskit_base_url` value breaks (REQ-WEB-00100), or null when it is valid or
  /// not set.
  static String? webCanvaskitBaseUrlProblem(String? value) {
    if (value == null) return null;
    if (value.isEmpty) return 'must not be empty';
    final https = value.startsWith('https://');
    if (value.contains('://') && !https) {
      return 'must be a path such as /canvaskit/ or an https:// address';
    }
    if (!https && !value.startsWith('/')) return 'must start with "/" or "https://"';
    if (!value.endsWith('/')) return 'must end with "/"';
    final rest = https ? value.substring('https://'.length) : value;
    if (https && (rest.isEmpty || rest.startsWith('/'))) return 'must include a host after "https://"';
    if (rest.contains('//')) return 'must not contain "//"';
    if (RegExp(r'[ \t\r\n\\?#]').hasMatch(value)) {
      return 'must not contain spaces, backslashes, "?" or "#"';
    }
    if (value.split('/').any((s) => s == '.' || s == '..')) {
      return 'must not contain "." or ".." segments';
    }
    return null;
  }

  /// The problems of a `build:` block as written, keyed by field name (`pwa_strategy`,
  /// `canvaskit_base_url`); empty when the block is absent or valid.
  static Map<String, String> webBuildProblems(WebBuild? build) {
    final pwa = webPwaStrategyProblem(build?.pwaStrategy);
    final url = webCanvaskitBaseUrlProblem(build?.canvaskitBaseUrl);
    return {
      if (pwa != null) 'pwa_strategy': pwa,
      if (url != null) 'canvaskit_base_url': url,
    };
  }

  /// The sites of a web platform after resolution (REQ-WEB-00170), in the order they are written.
  /// Account and branch fall back to `app.web.default.cloudflare`. A flavor's path is its
  /// `base_href`; it is null for a flavor that does not exist or sets none. Nothing is validated
  /// here, see [webSiteProblems].
  static List<ResolvedWebSite> resolveWebSites(WebPlatform web) => [
        for (final e in web.sites.entries)
          ResolvedWebSite(
            name: e.key,
            projectName: e.value.cloudflare?.projectName,
            accountId: e.value.cloudflare?.accountId ?? web.defaults.cloudflare?.accountId,
            branch: e.value.cloudflare?.branch ?? web.defaults.cloudflare?.branch,
            hubDir: e.value.hubDir,
            flavors: [
              for (final k in e.value.flavors)
                ResolvedWebSiteFlavor(key: k, path: web.flavors[k]?.baseHref),
            ],
          ),
      ];

  /// The problems of the sites (REQ-WEB-00160) as `app.web.site.<name>.<field>: <problem>`, sites in
  /// the order they are written and checks in a fixed order. The messages are the same in the Kotlin
  /// and Ruby cores (shared fixtures).
  static List<String> webSiteProblems(WebPlatform web) {
    final problems = <String>[];
    final claimedBy = <String, String>{};
    for (final e in web.sites.entries) {
      final name = e.key;
      final site = e.value;
      final pre = 'app.web.site.$name.';

      if (site.flavors.isEmpty) problems.add('${pre}flavors: must list at least one web flavor');

      final seen = <String>{};
      final good = <(String, String)>[];
      for (final key in site.flavors) {
        final flavor = web.flavors[key];
        if (flavor == null) {
          problems.add('${pre}flavors: "$key" is not a web flavor');
          continue;
        }
        if (!seen.add(key)) {
          problems.add('${pre}flavors: "$key" is listed twice');
          continue;
        }
        final owner = claimedBy[key];
        if (owner != null && owner != name) {
          problems.add('${pre}flavors: "$key" is already in site "$owner"');
          continue;
        }
        claimedBy.putIfAbsent(key, () => name);
        final href = flavor.baseHref;
        if (href == null) {
          problems.add('${pre}flavors: "$key" has no base_href');
          continue;
        }
        if (href == '/') {
          problems.add('${pre}flavors: "$key" has base_href "/", which is the site root; use another path');
          continue;
        }
        good.add((key, href));
      }
      for (var i = 0; i < good.length; i++) {
        for (var j = i + 1; j < good.length; j++) {
          final (a, pa) = good[i];
          final (b, pb) = good[j];
          if (pa.startsWith(pb) || pb.startsWith(pa)) {
            problems.add('${pre}flavors: "$a" ($pa) and "$b" ($pb) overlap');
          }
        }
      }

      final cf = site.cloudflare;
      if ((cf?.projectName ?? '').trim().isEmpty) {
        problems.add('${pre}cloudflare.project_name: must be set');
      }
      final mode = cf?.mode;
      if (mode != null && mode != 'pages') {
        problems.add('${pre}cloudflare.mode: must be "pages" (a site is one Pages deployment)');
      }

      final hub = site.hubDir;
      if (hub != null) {
        if (hub.isEmpty) {
          problems.add('${pre}hub_dir: must not be empty');
        } else if (hub.startsWith('/') || hub.contains(r'\') || (hub.length > 1 && hub[1] == ':')) {
          problems.add('${pre}hub_dir: must be a relative path');
        } else if (hub.split('/').contains('..')) {
          problems.add('${pre}hub_dir: must not contain ".." segments');
        }
      }
    }
    return problems;
  }

  static ResolvedBuildOutput resolveWebFlavor(
    WebFlavor flavor,
    WebDefault defaults,
    String buildType,
  ) {
    final bt = _effectiveBtConfig(
      flavor.buildTypes, defaults.buildTypes, buildType,
      flavorFirebase: flavor.firebase,
      defaultFirebase: defaults.firebase,
    );
    return ResolvedBuildOutput(
      flavorName:           '',
      buildType:            buildType,
      effectiveId:          IdNameResolver.resolveId(flavor.id ?? defaults.id ?? '', flavor.idSuffix, bt.idSuffix),
      effectiveName:        IdNameResolver.resolveName(flavor.name ?? defaults.name ?? '', flavor.nameSuffix, bt.nameSuffix),
      effectiveVersionName: flavor.versionName ?? defaults.versionName ?? '',
      effectiveVersionCode: flavor.versionCode ?? defaults.versionCode,
      effectiveMainFile:    flavor.mainFile ?? defaults.mainFile,
      effectiveFirebase:    bt.firebase,
      effectiveAuth:        bt.auth,
      effectiveGmsAdsId:    null,
      effectiveIcon:        flavor.icon ?? defaults.icon,
      effectiveCloudflare:  _resolveCloudflare(flavor.cloudflare, defaults.cloudflare),
      effectiveCustom:      _resolveCustom(
        defaultCustom:    defaults.custom,
        defaultBtCustom:  defaults.buildTypes[buildType]?.custom ?? const {},
        flavorCustom:     flavor.custom,
        flavorBtCustom:   flavor.buildTypes[buildType]?.custom ?? const {},
      ),
      effectiveDartDefines: _resolveDartDefines(
        defaultDefines:   defaults.dartDefines,
        defaultBtDefines: defaults.buildTypes[buildType]?.dartDefines ?? DartDefines.empty,
        flavorDefines:    flavor.dartDefines,
        flavorBtDefines:  flavor.buildTypes[buildType]?.dartDefines ?? DartDefines.empty,
      ),
    );
  }

  static ResolvedBuildOutput resolveWindowsFlavor(
    WindowsFlavor flavor,
    WindowsDefault defaults,
    String buildType,
  ) {
    final bt = _effectiveBtConfig(
      flavor.buildTypes, defaults.buildTypes, buildType,
      flavorFirebase: flavor.firebase,
      defaultFirebase: defaults.firebase,
    );
    return ResolvedBuildOutput(
      flavorName:           '',
      buildType:            buildType,
      effectiveId:          IdNameResolver.resolveId(flavor.id ?? defaults.id ?? '', flavor.idSuffix, bt.idSuffix),
      effectiveName:        IdNameResolver.resolveName(flavor.name ?? defaults.name ?? '', flavor.nameSuffix, bt.nameSuffix),
      effectiveVersionName: flavor.versionName ?? defaults.versionName ?? '',
      effectiveVersionCode: flavor.versionCode ?? defaults.versionCode,
      effectiveMainFile:    flavor.mainFile ?? defaults.mainFile,
      effectiveFirebase:    bt.firebase,
      effectiveAuth:        bt.auth,
      effectiveGmsAdsId:    null,
      effectiveIcon:        null,
      effectiveCustom:      _resolveCustom(
        defaultCustom:    defaults.custom,
        defaultBtCustom:  defaults.buildTypes[buildType]?.custom ?? const {},
        flavorCustom:     flavor.custom,
        flavorBtCustom:   flavor.buildTypes[buildType]?.custom ?? const {},
      ),
      effectiveDartDefines: _resolveDartDefines(
        defaultDefines:   defaults.dartDefines,
        defaultBtDefines: defaults.buildTypes[buildType]?.dartDefines ?? DartDefines.empty,
        flavorDefines:    flavor.dartDefines,
        flavorBtDefines:  flavor.buildTypes[buildType]?.dartDefines ?? DartDefines.empty,
      ),
    );
  }

  // ── Internal helpers ────────────────────────────────────────────────────────

  /// `firebase.additional` of [levels], most specific first: names are merged, and each
  /// key of a name comes from the most specific level that sets it (REQ-FIRE-00190).
  static Map<String, FirebaseAdditionalProject> _mergeAdditional(List<FirebaseConfig?> levels) {
    final merged = <String, FirebaseAdditionalProject>{};
    for (final level in levels.reversed) {
      level?.additional.forEach((name, entry) {
        final base = merged[name];
        merged[name] = FirebaseAdditionalProject(
          projectId:      entry.projectId      ?? base?.projectId,
          webAppId:       entry.webAppId       ?? base?.webAppId,
          serviceAccount: entry.serviceAccount ?? base?.serviceAccount,
        );
      });
    }
    return merged;
  }

  static BuildTypeConfig _effectiveBtConfig(
    Map<String, BuildTypeConfig> flavorBts,
    Map<String, BuildTypeConfig> defaultBts,
    String buildType, {
    FirebaseConfig? flavorFirebase,   // level 2: flavor.firebase
    FirebaseConfig? defaultFirebase,  // level 4: default.firebase
  }) {
    final f = flavorBts[buildType];
    final d = defaultBts[buildType];
    // Full 4-level cascade for every firebase field (most specific wins):
    //   L1: flavor.buildTypes[bt].firebase, L2: flavor.firebase,
    //   L3: default.buildTypes[bt].firebase, L4: default.firebase
    final effectiveProjectId = f?.firebase?.projectId
        ?? flavorFirebase?.projectId
        ?? d?.firebase?.projectId
        ?? defaultFirebase?.projectId;
    final effectiveConfigFile = f?.firebase?.configFile
        ?? flavorFirebase?.configFile
        ?? d?.firebase?.configFile
        ?? defaultFirebase?.configFile;
    final effectiveSa = f?.firebase?.serviceAccount
        ?? flavorFirebase?.serviceAccount
        ?? d?.firebase?.serviceAccount
        ?? defaultFirebase?.serviceAccount;
    final effectiveTarget = f?.firebase?.target
        ?? flavorFirebase?.target
        ?? d?.firebase?.target
        ?? defaultFirebase?.target;
    final effectiveAdditional = _mergeAdditional([
      f?.firebase, flavorFirebase, d?.firebase, defaultFirebase,
    ]);
    final firebase = (effectiveProjectId == null && effectiveConfigFile == null &&
            effectiveSa == null && effectiveTarget == null && effectiveAdditional.isEmpty) ? null
        : FirebaseConfig(
            projectId:      effectiveProjectId,
            configFile:     effectiveConfigFile,
            serviceAccount: effectiveSa,
            target:         effectiveTarget,
            additional:     effectiveAdditional,
          );
    return BuildTypeConfig(
      idSuffix:   IdNameResolver.effectiveBuildTypeSuffix(f?.idSuffix ?? '', d?.idSuffix ?? ''),
      nameSuffix: IdNameResolver.effectiveBuildTypeSuffix(f?.nameSuffix ?? '', d?.nameSuffix ?? ''),
      firebase:   firebase,
      auth:       _mergeAuthConfig(f?.auth, d?.auth),
    );
  }

  /// Deep-merges custom config in cascade priority order (lowest → highest):
  ///   default → default.buildType → flavor → flavor.buildType
  static CloudflareConfig _resolveCloudflare(CloudflareConfig? flavor, CloudflareConfig? defaults) =>
    CloudflareConfig(
      projectName: flavor?.projectName,
      accountId:   flavor?.accountId ?? defaults?.accountId,
      branch:      flavor?.branch    ?? defaults?.branch ?? 'main',
      mode:        flavor?.mode      ?? defaults?.mode   ?? 'pages',
    );

  static CustomConfig _resolveCustom({
    required CustomConfig defaultCustom,
    required CustomConfig defaultBtCustom,
    required CustomConfig flavorCustom,
    required CustomConfig flavorBtCustom,
  }) {
    CustomConfig merge(CustomConfig base, CustomConfig over) {
      if (over.isEmpty) return base;
      final result = Map<String, Map<String, dynamic>>.from(base);
      for (final e in over.entries) {
        result[e.key] = {...?result[e.key], ...e.value};
      }
      return result;
    }
    var result = merge(merge(merge(defaultCustom, defaultBtCustom), flavorCustom), flavorBtCustom);
    return result;
  }

  /// Shallow key-union across all four cascade levels — most specific key wins.
  static Map<String, String> _mergeDefinesMap(
    Map<String, String> default_,
    Map<String, String> defaultBt,
    Map<String, String> flavor,
    Map<String, String> flavorBt,
  ) =>
    {...default_, ...defaultBt, ...flavor, ...flavorBt};

  /// Resolves all four dart_defines sub-maps (common + three action scopes)
  /// independently.
  static DartDefines _resolveDartDefines({
    required DartDefines defaultDefines,
    required DartDefines defaultBtDefines,
    required DartDefines flavorDefines,
    required DartDefines flavorBtDefines,
  }) =>
    DartDefines(
      common: _mergeDefinesMap(
        defaultDefines.common, defaultBtDefines.common, flavorDefines.common, flavorBtDefines.common,
      ),
      compile: _mergeDefinesMap(
        defaultDefines.compile, defaultBtDefines.compile, flavorDefines.compile, flavorBtDefines.compile,
      ),
      run: _mergeDefinesMap(
        defaultDefines.run, defaultBtDefines.run, flavorDefines.run, flavorBtDefines.run,
      ),
      deploy: _mergeDefinesMap(
        defaultDefines.deploy, defaultBtDefines.deploy, flavorDefines.deploy, flavorBtDefines.deploy,
      ),
    );

  static AuthConfig? _mergeAuthConfig(AuthConfig? flavor, AuthConfig? defaults) {
    if (flavor == null) return defaults;
    if (defaults == null) return flavor;
    return AuthConfig(
      clientId:         flavor.clientId         ?? defaults.clientId,
      reversedClientId: flavor.reversedClientId ?? defaults.reversedClientId,
      others:           {...defaults.others, ...flavor.others},
    );
  }
}
