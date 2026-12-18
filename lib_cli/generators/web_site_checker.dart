import 'dart:io';
import 'package:path/path.dart' as p;
import '../vendor/ann_flavor_core/ann_flavor_core.dart' as core;

/// One finding of [WebSiteChecker]. Every finding is an error: a site that breaks a rule cannot be
/// assembled.
class WebSiteFinding {
  final String path;
  final String message;
  final String? fix;
  const WebSiteFinding(this.path, this.message, {this.fix});
}

/// REQ-WEB-00160 and REQ-WEB-00180: checks the `app.web.site` blocks before anything is built.
class WebSiteChecker {
  /// The rule problems come from the core (`app.web.site.<name>.<field>: <problem>`, split at the
  /// first ": "). The file checks need the project folder: for a site with a usable `hub_dir`, the
  /// folder must exist, be a folder, and hold nothing where a flavor is served.
  static List<WebSiteFinding> check(String projectRoot, core.WebPlatform web) {
    final findings = <WebSiteFinding>[];
    final problems = core.AnnSpecResolver.webSiteProblems(web);
    for (final problem in problems) {
      final i = problem.indexOf(': ');
      findings.add(i < 0
          ? WebSiteFinding('app.web.site', problem)
          : WebSiteFinding(problem.substring(0, i), problem.substring(i + 2)));
    }

    for (final site in core.AnnSpecResolver.resolveWebSites(web)) {
      final hub = site.hubDir;
      if (hub == null) continue;
      final hubPath = 'app.web.site.${site.name}.hub_dir';
      // a hub path the core already rejected (empty, absolute, "..") is not looked at on disk
      if (problems.any((q) => q.startsWith('$hubPath:'))) continue;

      final dir = Directory(p.join(projectRoot, hub));
      if (File(dir.path).existsSync()) {
        findings.add(WebSiteFinding(hubPath, '"$hub" is a file, not a folder.',
            fix: 'Point hub_dir at the folder that holds the hub page.'));
        continue;
      }
      if (!dir.existsSync()) {
        findings.add(WebSiteFinding(hubPath, '"$hub" does not exist.',
            fix:
                'Create the folder with the hub page (and _headers or _redirects), or remove hub_dir.'));
        continue;
      }

      for (final f in site.flavors) {
        final path = f.path;
        if (path == null) continue;
        final taken = _taken(dir, path);
        if (taken == null) continue;
        findings.add(WebSiteFinding(
          hubPath,
          'The hub folder "$hub" holds "$taken", which is where flavor "${f.key}" is served ($path).',
          fix:
              'Rename or move "$taken" in the hub folder, or give the flavor another base_href.',
        ));
      }
    }
    return findings;
  }

  /// The hub entry in the way of a flavor served at [path]: one at the path itself, or a file where
  /// one of its folders goes. Folders above the path may hold pages of their own. Names are compared
  /// exactly, so a case-insensitive disk answers like the host.
  static String? _taken(Directory hub, String path) {
    final segments = path.split('/').where((s) => s.isNotEmpty).toList();
    var folder = hub;
    for (var i = 0; i < segments.length; i++) {
      FileSystemEntity? entry;
      for (final e in folder.listSync()) {
        if (p.basename(e.path) == segments[i]) entry = e;
      }
      if (entry == null) return null;
      final below = Directory(entry.path);
      if (i == segments.length - 1 || !below.existsSync()) {
        return segments.sublist(0, i + 1).join('/');
      }
      folder = below;
    }
    return null;
  }
}
