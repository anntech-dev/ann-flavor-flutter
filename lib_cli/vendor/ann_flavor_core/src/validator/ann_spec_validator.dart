import '../model/ann_spec_model.dart';
import '../resolver/ann_spec_resolver.dart';

class AnnSpecValidator {
  static List<String> validate(AnnSpec spec) {
    final errors = <String>[];
    _validateAndroid(spec.app.android, errors);
    _validateIos(spec.app.ios, errors);
    _validateWeb(spec.app.web, errors);
    _validateWindows(spec.app.windows, errors);
    errors.addAll(additionalFirebaseErrors(spec));
    return errors;
  }

  static final _additionalName = RegExp(r'^[a-z][a-z0-9_]*$');

  /// The errors of `firebase.additional` alone (REQ-FIRE-00190).
  static List<String> additionalFirebaseErrors(AnnSpec spec) {
    final errors = <String>[];
    final android = spec.app.android;
    final ios = spec.app.ios;
    final web = spec.app.web;
    final windows = spec.app.windows;

    void notAllowed(String path, FirebaseConfig? top, Map<String, BuildTypeConfig> buildTypes) {
      final blocks = {
        '$path.firebase': top,
        for (final e in buildTypes.entries) '$path.build_types.${e.key}.firebase': e.value.firebase,
      };
      blocks.forEach((at, block) {
        if (block != null && block.additional.isNotEmpty) {
          errors.add('$at.additional: only a web platform may name additional Firebase projects');
        }
      });
    }

    if (android != null) {
      notAllowed('android.default', android.defaults.firebase, android.defaults.buildTypes);
      android.flavors.forEach((n, f) => notAllowed('android.flavor.$n', f.firebase, f.buildTypes));
    }
    if (ios != null) {
      notAllowed('ios.default', ios.defaults.firebase, ios.defaults.buildTypes);
      ios.flavors.forEach((n, f) => notAllowed('ios.flavor.$n', f.firebase, f.buildTypes));
    }
    if (windows != null) {
      notAllowed('windows.default', windows.defaults.firebase, windows.defaults.buildTypes);
      windows.flavors.forEach((n, f) => notAllowed('windows.flavor.$n', f.firebase, f.buildTypes));
    }
    if (web == null) return errors;

    // What each build of the app would get, so that project_id may come from another level.
    final resolved = AnnSpecResolver.resolveAll(spec, buildTypes: const ['release', 'debug']).web;
    final badNames = <String>{};
    resolved.forEach((flavor, r) {
      r.byBuildType.forEach((buildType, output) {
        output.effectiveFirebase?.additional.forEach((name, entry) {
          if (!_additionalName.hasMatch(name)) badNames.add(name);
          if (entry.projectId == null || entry.projectId!.trim().isEmpty) {
            errors.add('web.flavor.$flavor: firebase.additional.$name has no project_id ($buildType)');
          }
        });
      });
    });
    for (final name in badNames) {
      errors.add("firebase.additional.$name: a name is lower case letters, digits and '_', starting with a letter");
    }
    return errors;
  }

  static void _validateAndroid(AndroidPlatform? android, List<String> errors) {
    if (android == null) return;
    final d = android.defaults;
    if (d.id == null || d.id!.isEmpty) {
      errors.add('android.default.id is required');
    }
    final flavorsMissingVersionCode =
        android.flavors.values.any((f) => f.versionCode == null);
    if (d.versionCode == null) {
      if (flavorsMissingVersionCode) {
        errors.add('android.default.version_code is required');
      }
    } else if (d.versionCode! <= 0) {
      errors.add('android.default.version_code must be a positive integer');
    }
    android.flavors.forEach((name, flavor) {
      final finalId = (flavor.id ?? d.id ?? '') + flavor.idSuffix;
      if (finalId.isEmpty) {
        errors.add('android.flavor.$name: finalId is empty (set id or id_suffix)');
      }
      if (flavor.versionCode == null && d.versionCode == null) {
        errors.add('android.flavor.$name: version_code is required');
      }
    });
  }

  static void _validateIos(IosPlatform? ios, List<String> errors) {
    if (ios == null) return;
    final d = ios.defaults;
    if (d.id == null || d.id!.isEmpty) {
      errors.add('ios.default.id is required');
    }
    final flavorsMissingVersionCode =
        ios.flavors.values.any((f) => f.versionCode == null);
    if (d.versionCode == null) {
      if (flavorsMissingVersionCode) {
        errors.add('ios.default.version_code is required');
      }
    } else if (d.versionCode! <= 0) {
      errors.add('ios.default.version_code must be a positive integer');
    }
    ios.flavors.forEach((name, flavor) {
      final finalId = (flavor.id ?? d.id ?? '') + flavor.idSuffix;
      if (finalId.isEmpty) {
        errors.add('ios.flavor.$name: finalId is empty (set id or id_suffix)');
      }
      if (flavor.versionCode == null && d.versionCode == null) {
        errors.add('ios.flavor.$name: version_code is required');
      }
    });
  }

  static void _validateWeb(WebPlatform? web, List<String> errors) {
    if (web == null) return;
    final d = web.defaults;
    if (d.id == null || d.id!.isEmpty) {
      errors.add('web.default.id is required');
    }
    final flavorsMissingVersionCode =
        web.flavors.values.any((f) => f.versionCode == null);
    if (d.versionCode == null) {
      if (flavorsMissingVersionCode) {
        errors.add('web.default.version_code is required');
      }
    } else if (d.versionCode! <= 0) {
      errors.add('web.default.version_code must be a positive integer');
    }
    web.flavors.forEach((name, flavor) {
      if (flavor.versionCode == null && d.versionCode == null) {
        errors.add('web.flavor.$name: version_code is required');
      }
    });
  }

  static void _validateWindows(WindowsPlatform? windows, List<String> errors) {
    if (windows == null) return;
    final d = windows.defaults;
    if (d.id == null || d.id!.isEmpty) {
      errors.add('windows.default.id is required');
    }
    final flavorsMissingVersionCode =
        windows.flavors.values.any((f) => f.versionCode == null);
    if (d.versionCode == null) {
      if (flavorsMissingVersionCode) {
        errors.add('windows.default.version_code is required');
      }
    } else if (d.versionCode! <= 0) {
      errors.add('windows.default.version_code must be a positive integer');
    }
    windows.flavors.forEach((name, flavor) {
      if (flavor.versionCode == null && d.versionCode == null) {
        errors.add('windows.flavor.$name: version_code is required');
      }
    });
  }
}
