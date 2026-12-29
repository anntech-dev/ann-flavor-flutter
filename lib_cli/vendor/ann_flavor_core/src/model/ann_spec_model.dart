// ─── Top-level ───────────────────────────────────────────────────────────────

class AnnSpec {
  final AnnApp app;
  final bool enabled;
  final DebugConfig debugConfig;
  final ToolingConfig? tooling;
  final FunctionsConfig? functions;
  final FirebaseBlock? firebase;
  final LinksConfig? links;

  const AnnSpec({
    this.app = const AnnApp(),
    this.enabled = true,
    this.debugConfig = const DebugConfig(),
    this.tooling,
    this.functions,
    this.firebase,
    this.links,
  });

  /// Whether flavor [flavorKey] has an entry under `app.<platformKey>.flavor`
  /// in the spec — i.e. whether this flavor actually targets that platform.
  ///
  /// [platformKey] is `'android'`, `'ios'`, `'web'`, or `'windows'` (any
  /// other value returns `false`). This says nothing about whether the
  /// platform itself is configured for the app at all — a platform absent
  /// from `app` entirely (`app.<platformKey> == null`) also returns `false`
  /// here, the same as a platform that exists but doesn't list this flavor.
  /// Callers that need to distinguish those two cases (e.g. to decide
  /// whether to throw a programming-error vs. return a benign "not
  /// present") should check `app.<platformKey> == null` separately.
  bool flavorExistsOn(String platformKey, String flavorKey) {
    switch (platformKey) {
      case 'android': return app.android?.flavors.containsKey(flavorKey) ?? false;
      case 'ios':     return app.ios?.flavors.containsKey(flavorKey) ?? false;
      case 'web':     return app.web?.flavors.containsKey(flavorKey) ?? false;
      case 'windows': return app.windows?.flavors.containsKey(flavorKey) ?? false;
      default:        return false;
    }
  }
}

// ─── Tooling (REQ-TOOL-00010 — top-level, non-cascading) ──────────────────────

class ToolingConfig {
  final String? gradlePlugin;
  final String? cocoapodsPlugin;
  final String? fastlanePlugin;

  const ToolingConfig({this.gradlePlugin, this.cocoapodsPlugin, this.fastlanePlugin});
}

// ─── Functions (REQ-FUNC-00010 — top-level, non-cascading) ────────────────────

class FunctionsProject {
  final String? projectId;
  final String? serviceAccount;

  const FunctionsProject({this.projectId, this.serviceAccount});
}

class FunctionsCodebase {
  final String source;
  final Map<String, String> params;
  final Map<String, Map<String, String>> projectParams;

  const FunctionsCodebase({
    this.source = 'functions',
    this.params = const {},
    this.projectParams = const {},
  });
}

class FunctionsConfig {
  final Map<String, FunctionsProject> projects;
  final Map<String, FunctionsCodebase> codebases;

  const FunctionsConfig({this.projects = const {}, this.codebases = const {}});
}

// ─── Firebase (REQ-RULE-00010 — top-level, non-cascading) ────────────────────
//
// One parent key for everything Firebase: shared projects, functions codebases
// and rules. The top-level `functions:` block above is the deprecated form;
// AnnSpecResolver.resolveFirebaseBlock merges both into one view (REQ-RULE-00030).

class FirebaseProject {
  final String? projectId;
  final String? serviceAccount;
  final String? storageBucket;

  const FirebaseProject({this.projectId, this.serviceAccount, this.storageBucket});
}

class FirebaseFunctions {
  final Map<String, FunctionsCodebase> codebases;

  const FirebaseFunctions({this.codebases = const {}});
}

class FirestoreRules {
  final String source;
  final String? indexes;
  final String? database;

  const FirestoreRules({this.source = 'firestore.rules', this.indexes, this.database});
}

class StorageRules {
  final String source;
  final String? cors;

  const StorageRules({this.source = 'storage.rules', this.cors});
}

class RulesConfig {
  final FirestoreRules? firestore;
  final StorageRules? storage;

  const RulesConfig({this.firestore, this.storage});
}

class FirebaseBlock {
  final Map<String, FirebaseProject> projects;
  final FirebaseFunctions? functions;
  final RulesConfig? rules;

  const FirebaseBlock({this.projects = const {}, this.functions, this.rules});
}

// ─── Links (REQ-LINK-00010 — top-level, non-cascading) ────────────────────────

class LinksAndroid {
  final List<String> sha256Fingerprints;
  final List<String> debugSha256Fingerprints;

  const LinksAndroid({this.sha256Fingerprints = const [], this.debugSha256Fingerprints = const []});
}

class LinksIos {
  final String? teamId;

  const LinksIos({this.teamId});
}

class LinksDefault {
  final String? domain;
  final LinksAndroid? android;
  final LinksIos? ios;

  const LinksDefault({this.domain, this.android, this.ios});
}

class LinksFlavor {
  final String? domain;
  final String? pathPrefix;
  final List<String> alsoHandles;
  final LinksAndroid? android;
  final LinksIos? ios;

  const LinksFlavor({this.domain, this.pathPrefix, this.alsoHandles = const [], this.android, this.ios});
}

class LinksConfig {
  final String? serveFrom;
  final String? wellKnownDir;
  final LinksDefault? defaults;
  final Map<String, LinksFlavor> flavors;

  const LinksConfig({this.serveFrom, this.wellKnownDir, this.defaults, this.flavors = const {}});
}

class AnnApp {
  final AndroidPlatform? android;
  final IosPlatform? ios;
  final WebPlatform? web;
  final WindowsPlatform? windows;
  final GeneralConfig? general;
  final AnnIntegrations? integrations;

  const AnnApp({this.android, this.ios, this.web, this.windows, this.general, this.integrations});
}

// ─── Integrations ─────────────────────────────────────────────────────────────

class AnnIntegrations {
  final bool fastlane;
  final bool melos;
  final bool firebase;

  const AnnIntegrations({this.fastlane = false, this.melos = false, this.firebase = false});
}

// ─── Android ─────────────────────────────────────────────────────────────────

class AndroidPlatform {
  final AndroidDefault defaults;
  final Map<String, AndroidFlavor> flavors;

  const AndroidPlatform({
    this.defaults = const AndroidDefault(),
    this.flavors = const {},
  });
}

class AndroidDefault {
  final String? id;
  final String? name;
  final String? versionName;
  final int? versionCode;
  final String? mainFile;
  final AdmobConfig? admob;
  final String? icon;
  final FirebaseConfig? firebase;
  final AndroidSdk? sdk;
  final AndroidCredentials? credentials;
  final Map<String, BuildTypeConfig> buildTypes;
  final CustomConfig custom;
  final DartDefines dartDefines;

  const AndroidDefault({
    this.id,
    this.name,
    this.versionName,
    this.versionCode,
    this.mainFile,
    this.admob,
    this.icon,
    this.firebase,
    this.sdk,
    this.credentials,
    this.buildTypes = const {},
    this.custom = const {},
    this.dartDefines = DartDefines.empty,
  });
}

class AndroidFlavor {
  final String? id;
  final String idSuffix;
  final String? name;
  final String nameSuffix;
  final String? versionName;
  final int? versionCode;
  final String? mainFile;
  final AdmobConfig? admob;
  final String? icon;
  final FirebaseConfig? firebase;
  final FlavorStores? stores;
  final AndroidCredentials? credentials;
  final Map<String, BuildTypeConfig> buildTypes;
  final CustomConfig custom;
  final DartDefines dartDefines;

  const AndroidFlavor({
    this.id,
    this.idSuffix = '',
    this.name,
    this.nameSuffix = '',
    this.versionName,
    this.versionCode,
    this.mainFile,
    this.admob,
    this.icon,
    this.firebase,
    this.stores,
    this.credentials,
    this.buildTypes = const {},
    this.custom = const {},
    this.dartDefines = DartDefines.empty,
  });
}

class AndroidSdk {
  final int? minSdk;
  final int? compileSdk;
  final int? targetSdk;

  const AndroidSdk({this.minSdk, this.compileSdk, this.targetSdk});
}

class AndroidCredentials {
  final AndroidSigning? signing;
  final GooglePlayCredentials? googlePlay;
  final SamsungGalaxyCredentials? samsungGalaxy;
  final AmazonCredentials? amazon;

  const AndroidCredentials({this.signing, this.googlePlay, this.samsungGalaxy, this.amazon});
}

class AndroidSigning {
  final String? keyFile;
  const AndroidSigning({this.keyFile});
}

class GooglePlayCredentials {
  final String? apiKey;
  const GooglePlayCredentials({this.apiKey});
}

class SamsungGalaxyCredentials {
  final String? sellerId;
  final String? apiKey;
  const SamsungGalaxyCredentials({this.sellerId, this.apiKey});
}

class AmazonCredentials {
  final String? clientId;
  final String? clientSecret;
  const AmazonCredentials({this.clientId, this.clientSecret});
}

// ─── iOS ─────────────────────────────────────────────────────────────────────

class IosPlatform {
  final IosDefault defaults;
  final Map<String, IosFlavor> flavors;

  const IosPlatform({
    this.defaults = const IosDefault(),
    this.flavors = const {},
  });
}

class IosSdk {
  final String? ios;
  final String? swiftVersion;

  const IosSdk({this.ios, this.swiftVersion});
}

class IosDefault {
  final String? id;
  final String? name;
  final String? versionName;
  final int? versionCode;
  final String? mainFile;
  final AdmobConfig? admob;
  final String? icon;
  final FirebaseConfig? firebase;
  final IosCredentials? credentials;
  final Map<String, BuildTypeConfig> buildTypes;
  final CustomConfig custom;
  final DartDefines dartDefines;
  final Map<String, String> env;
  final InfoPlistValue? infoPlist;
  final EntitlementsValue? entitlements;
  final ExportOptionsValue? exportOptions;
  final IosSdk? sdk;

  const IosDefault({
    this.id,
    this.name,
    this.versionName,
    this.versionCode,
    this.mainFile,
    this.admob,
    this.icon,
    this.firebase,
    this.credentials,
    this.buildTypes = const {},
    this.custom = const {},
    this.dartDefines = DartDefines.empty,
    this.env = const {},
    this.infoPlist,
    this.entitlements,
    this.exportOptions,
    this.sdk,
  });
}

class IosFlavor {
  final String? id;
  final String idSuffix;
  final String? name;
  final String nameSuffix;
  final String? versionName;
  final int? versionCode;
  final String? mainFile;
  final AdmobConfig? admob;
  final String? icon;
  final FirebaseConfig? firebase;
  final FlavorStores? stores;
  final IosCredentials? credentials;
  final Map<String, BuildTypeConfig> buildTypes;
  final CustomConfig custom;
  final DartDefines dartDefines;
  final Map<String, String> env;
  final InfoPlistValue? infoPlist;
  final EntitlementsValue? entitlements;
  final ExportOptionsValue? exportOptions;

  const IosFlavor({
    this.id,
    this.idSuffix = '',
    this.name,
    this.nameSuffix = '',
    this.versionName,
    this.versionCode,
    this.mainFile,
    this.admob,
    this.icon,
    this.firebase,
    this.stores,
    this.credentials,
    this.buildTypes = const {},
    this.custom = const {},
    this.dartDefines = DartDefines.empty,
    this.env = const {},
    this.infoPlist,
    this.entitlements,
    this.exportOptions,
  });
}

class IosCredentials {
  final IosSigning? signing;
  final AppStoreCredentials? appStore;

  const IosCredentials({this.signing, this.appStore});
}

class IosSigning {
  final String? teamId;
  const IosSigning({this.teamId});
}

class AppStoreCredentials {
  final String? apiKey;

  const AppStoreCredentials({this.apiKey});
}

// ─── Web ─────────────────────────────────────────────────────────────────────

class WebPlatform {
  final WebDefault defaults;
  final Map<String, WebFlavor> flavors;
  final Map<String, WebSite> sites;

  const WebPlatform({
    this.defaults = const WebDefault(),
    this.flavors = const {},
    this.sites = const {},
  });
}

/// One `app.web.site.<name>` block (REQ-WEB-00150): web flavors published as one site. The path of
/// a flavor is its `base_href`; the site only lists the flavors.
class WebSite {
  final List<String> flavors;
  final CloudflareConfig? cloudflare;
  final String? hubDir;

  const WebSite({this.flavors = const [], this.cloudflare, this.hubDir});
}

/// A site after resolution (REQ-WEB-00170): account and branch fall back to the web default.
class ResolvedWebSite {
  final String name;
  final String? projectName;
  final String? accountId;
  final String? branch;
  final String? hubDir;
  final List<ResolvedWebSiteFlavor> flavors;

  const ResolvedWebSite({
    required this.name,
    this.projectName,
    this.accountId,
    this.branch,
    this.hubDir,
    this.flavors = const [],
  });
}

/// A flavor of a site with its path, which is null when the flavor is unknown or sets no `base_href`.
class ResolvedWebSiteFlavor {
  final String key;
  final String? path;

  const ResolvedWebSiteFlavor({required this.key, this.path});
}

class CloudflareConfig {
  final String? projectName;
  final String? accountId;
  final String? branch;
  final String? mode;

  const CloudflareConfig({this.projectName, this.accountId, this.branch, this.mode});
}

/// The `build:` block of a web default or flavor (REQ-WEB-00080): options for `flutter build web`
/// and the bootstrap file. Both fields are optional and cascade flavor → default.
class WebBuild {
  final String? pwaStrategy;
  final String? canvaskitBaseUrl;

  const WebBuild({this.pwaStrategy, this.canvaskitBaseUrl});
}

class WebDefault {
  final String? id;
  final String? name;
  final String? versionName;
  final int? versionCode;
  final String? mainFile;
  final String? icon;
  final WebBuild? build;
  final CloudflareConfig? cloudflare;
  final FirebaseConfig? firebase;
  final Map<String, BuildTypeConfig> buildTypes;
  final CustomConfig custom;
  final DartDefines dartDefines;

  const WebDefault({
    this.id, this.name, this.versionName, this.versionCode, this.mainFile,
    this.icon,
    this.build,
    this.cloudflare,
    this.firebase,
    this.buildTypes = const {},
    this.custom = const {},
    this.dartDefines = DartDefines.empty,
  });
}

class WebFlavor {
  final String? id;
  final String idSuffix;
  final String? name;
  final String nameSuffix;
  final String? versionName;
  final int? versionCode;
  final String? mainFile;
  final String? icon;
  final String? baseHref;
  final WebBuild? build;
  final CloudflareConfig? cloudflare;
  final FirebaseConfig? firebase;
  final Map<String, BuildTypeConfig> buildTypes;
  final CustomConfig custom;
  final DartDefines dartDefines;

  const WebFlavor({
    this.id, this.idSuffix = '', this.name, this.nameSuffix = '',
    this.versionName, this.versionCode, this.mainFile,
    this.icon,
    this.baseHref,
    this.build,
    this.cloudflare,
    this.firebase,
    this.buildTypes = const {},
    this.custom = const {},
    this.dartDefines = DartDefines.empty,
  });
}

// ─── Windows ─────────────────────────────────────────────────────────────────

class WindowsPlatform {
  final WindowsDefault defaults;
  final Map<String, WindowsFlavor> flavors;

  const WindowsPlatform({this.defaults = const WindowsDefault(), this.flavors = const {}});
}

class WindowsDefault {
  final String? id;
  final String? name;
  final String? versionName;
  final int? versionCode;
  final String? mainFile;
  final FirebaseConfig? firebase;
  final Map<String, BuildTypeConfig> buildTypes;
  final CustomConfig custom;
  final DartDefines dartDefines;

  const WindowsDefault({
    this.id, this.name, this.versionName, this.versionCode, this.mainFile,
    this.firebase,
    this.buildTypes = const {},
    this.custom = const {},
    this.dartDefines = DartDefines.empty,
  });
}

class WindowsFlavor {
  final String? id;
  final String idSuffix;
  final String? name;
  final String nameSuffix;
  final String? versionName;
  final int? versionCode;
  final String? mainFile;
  final FirebaseConfig? firebase;
  final Map<String, BuildTypeConfig> buildTypes;
  final CustomConfig custom;
  final DartDefines dartDefines;

  const WindowsFlavor({
    this.id, this.idSuffix = '', this.name, this.nameSuffix = '',
    this.versionName, this.versionCode, this.mainFile,
    this.firebase,
    this.buildTypes = const {},
    this.custom = const {},
    this.dartDefines = DartDefines.empty,
  });
}

// ─── Shared types ─────────────────────────────────────────────────────────────

/// `Map<groupName, Map<key, value>>` — the raw custom config at one spec level.
typedef CustomConfig = Map<String, Map<String, dynamic>>;

/// `compile`/`run`/`deploy` are reserved action-scope sub-keys (REQ-DDEF-00015).
/// [common] holds keys declared directly under `dart_defines` — they apply to every
/// action. Each action map is resolved as an addition on top of [common], never a
/// replacement.
class DartDefines {
  final Map<String, String> common;
  final Map<String, String> compile;
  final Map<String, String> run;
  final Map<String, String> deploy;

  const DartDefines({
    this.common = const {},
    this.compile = const {},
    this.run = const {},
    this.deploy = const {},
  });

  static const empty = DartDefines();
}

class BuildTypeConfig {
  final String idSuffix;
  final String nameSuffix;
  final AdmobConfig? admob;
  final FirebaseConfig? firebase;
  final AuthConfig? auth;
  final CustomConfig custom;
  final bool? minifyEnabled;
  final bool? shrinkResources;
  final bool? lintCheckReleaseBuilds;
  final String? ndkVersion;
  final String? ndkDebugSymbolLevel;
  final List<String> ndkAbiFilters;
  final DartDefines dartDefines;
  final Map<String, String> env;
  final InfoPlistValue? infoPlist;
  final EntitlementsValue? entitlements;
  final ExportOptionsValue? exportOptions;

  const BuildTypeConfig({
    this.idSuffix = '',
    this.nameSuffix = '',
    this.admob,
    this.firebase,
    this.auth,
    this.custom = const {},
    this.minifyEnabled,
    this.shrinkResources,
    this.lintCheckReleaseBuilds,
    this.ndkVersion,
    this.ndkDebugSymbolLevel,
    this.ndkAbiFilters = const [],
    this.dartDefines = DartDefines.empty,
    this.env = const {},
    this.infoPlist,
    this.entitlements,
    this.exportOptions,
  });
}

class AdmobConfig {
  final String? gmsAdsId;
  const AdmobConfig({this.gmsAdsId});
}

class FirebaseConfig {
  final String? projectId;
  final String? configFile;
  final String? serviceAccount;
  final String? target;
  /// Extra Firebase projects of a web app, by name (REQ-FIRE-00190).
  final Map<String, FirebaseAdditionalProject> additional;

  const FirebaseConfig({this.projectId, this.configFile, this.serviceAccount, this.target,
      this.additional = const {}});
}

class FirebaseAdditionalProject {
  final String? projectId;
  final String? webAppId;
  final String? serviceAccount;

  const FirebaseAdditionalProject({this.projectId, this.webAppId, this.serviceAccount});
}

// ─── Info.plist raw overrides (iOS only; structurally valid on the shared
// BuildTypeConfig like admob/custom, but semantically meaningful only for iOS
// generators) ──────────────────────────────────────────────────────────────

/// Either an inline map of raw Info.plist key -> value pairs ([values]), or a
/// path to a standalone .yaml/.plist file carrying the same shape ([path]).
/// Exactly one of the two is set. File-path resolution happens in the
/// consuming plugin (ann-flavor-flutter), not here — the core only models
/// which of the two forms was written in annspec.yaml.
class InfoPlistValue {
  final Map<String, dynamic>? values;
  final String? path;

  const InfoPlistValue.inline(Map<String, dynamic> this.values) : path = null;
  const InfoPlistValue.filePath(String this.path) : values = null;
}

// ─── Entitlements raw overrides (iOS only; structurally valid on the shared
// BuildTypeConfig like info_plist, but semantically meaningful only for iOS
// generators) ───────────────────────────────────────────────────────────────

/// Either an inline map of raw entitlement key -> value pairs ([values]), or
/// a path to a standalone .yaml/.plist file carrying the same shape
/// ([path]). Exactly one of the two is set. File-path resolution happens in
/// the consuming plugin (ann-flavor-flutter), not here — the core only
/// models which of the two forms was written in annspec.yaml. Same shape as
/// [InfoPlistValue] deliberately — entitlements resolution mirrors
/// info_plist's cascade and template-merge design exactly.
class EntitlementsValue {
  final Map<String, dynamic>? values;
  final String? path;

  const EntitlementsValue.inline(Map<String, dynamic> this.values) : path = null;
  const EntitlementsValue.filePath(String this.path) : values = null;
}

// ─── Export options raw overrides (iOS only; structurally valid on the shared
// BuildTypeConfig like info_plist/entitlements, but semantically meaningful
// only for iOS Fastlane consumers) ────────────────────────────────────────────

/// Either an inline map of raw exportOptions.plist key -> value pairs
/// ([values]), or a path to a standalone .yaml/.plist file carrying the same
/// shape ([path]). Exactly one of the two is set. This is a fully opaque
/// override layer merged on top of a generator-computed base layer (team ID,
/// provisioning profile) — the core has no knowledge of which Apple keys are
/// valid, matching info_plist/entitlements' treatment of free-form plist
/// content. Same shape as [EntitlementsValue] deliberately.
class ExportOptionsValue {
  final Map<String, dynamic>? values;
  final String? path;

  const ExportOptionsValue.inline(Map<String, dynamic> this.values) : path = null;
  const ExportOptionsValue.filePath(String this.path) : values = null;
}

class AuthConfig {
  final String? clientId;
  final String? reversedClientId;
  final Map<String, String> others;

  const AuthConfig({this.clientId, this.reversedClientId, this.others = const {}});
}

class FlavorStores {
  final GooglePlayFlavorStore?    googlePlay;
  final SamsungGalaxyFlavorStore? samsungGalaxy;
  final AmazonFlavorStore?        amazon;
  final AppStoreFlavorStore?      appStore;

  const FlavorStores({this.googlePlay, this.samsungGalaxy, this.amazon, this.appStore});
}

class GooglePlayFlavorStore {
  final int? priority;
  const GooglePlayFlavorStore({this.priority});
}

class SamsungGalaxyFlavorStore {
  final String? appId;
  const SamsungGalaxyFlavorStore({this.appId});
}

class AmazonFlavorStore {
  final String? appId;
  const AmazonFlavorStore({this.appId});
}

class AppStoreFlavorStore {
  final String? appleId;
  final String? teamId;

  const AppStoreFlavorStore({this.appleId, this.teamId});
}

class GeneralConfig {
  const GeneralConfig();
}

class DebugConfig {
  final bool printDebug;
  final bool printBuildAndFlavorInfo;
  final bool printSdkVersions;
  final bool printReleaseBuildTypeInfo;

  const DebugConfig({
    this.printDebug = false,
    this.printBuildAndFlavorInfo = true,
    this.printSdkVersions = true,
    this.printReleaseBuildTypeInfo = false,
  });
}

// ─── Resolved output types ────────────────────────────────────────────────────

class ResolvedSpec {
  final Map<String, ResolvedFlavor> android;
  final Map<String, ResolvedFlavor> ios;
  final Map<String, ResolvedFlavor> web;
  final Map<String, ResolvedFlavor> windows;

  const ResolvedSpec({
    this.android = const {},
    this.ios = const {},
    this.web = const {},
    this.windows = const {},
  });
}

class ResolvedFlavor {
  final String flavorName;
  final Map<String, ResolvedBuildOutput> byBuildType;

  const ResolvedFlavor({required this.flavorName, required this.byBuildType});
}

class ResolvedBuildOutput {
  final String flavorName;
  final String buildType;
  final String effectiveId;
  final String effectiveName;
  final String effectiveVersionName;
  final int? effectiveVersionCode;
  final String? effectiveMainFile;
  final FirebaseConfig? effectiveFirebase;
  final AuthConfig? effectiveAuth;
  final String? effectiveGmsAdsId;
  final String? effectiveIcon;
  final CloudflareConfig? effectiveCloudflare;
  final CustomConfig effectiveCustom;
  final DartDefines effectiveDartDefines;
  final Map<String, String> effectiveEnv;
  final InfoPlistValue? effectiveInfoPlist;
  final EntitlementsValue? effectiveEntitlements;
  final ExportOptionsValue? effectiveExportOptions;

  const ResolvedBuildOutput({
    required this.flavorName,
    required this.buildType,
    required this.effectiveId,
    required this.effectiveName,
    required this.effectiveVersionName,
    this.effectiveVersionCode,
    this.effectiveMainFile,
    this.effectiveFirebase,
    this.effectiveAuth,
    this.effectiveGmsAdsId,
    this.effectiveIcon,
    this.effectiveCloudflare,
    this.effectiveCustom = const {},
    this.effectiveDartDefines = DartDefines.empty,
    this.effectiveEnv = const {},
    this.effectiveInfoPlist,
    this.effectiveEntitlements,
    this.effectiveExportOptions,
  });
}
