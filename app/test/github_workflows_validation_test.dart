// ignore_for_file: depend_on_referenced_packages

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yaml/yaml.dart';

Directory _resolveRepoRoot() {
  var dir = Directory.current.absolute;
  for (var i = 0; i < 6; i++) {
    final marker = File(
      '${dir.path}${Platform.pathSeparator}.github${Platform.pathSeparator}workflows${Platform.pathSeparator}ci.yml',
    );
    if (marker.existsSync()) {
      return dir;
    }
    final parent = dir.parent;
    if (parent.path == dir.path) {
      break;
    }
    dir = parent;
  }
  throw StateError(
    'Unable to locate repository root from ${Directory.current.path}',
  );
}

void main() {
  test(
    'Subphase 17.1.1 GitHub Actions ci.yml, release.yml, and Windows Inno Setup template are valid and complete',
    () {
      final root = _resolveRepoRoot();
      final ciText = File(
        '${root.path}${Platform.pathSeparator}.github${Platform.pathSeparator}workflows${Platform.pathSeparator}ci.yml',
      ).readAsStringSync();
      final releaseText = File(
        '${root.path}${Platform.pathSeparator}.github${Platform.pathSeparator}workflows${Platform.pathSeparator}release.yml',
      ).readAsStringSync();

      final ciDoc = loadYaml(ciText) as YamlMap;
      final releaseDoc = loadYaml(releaseText) as YamlMap;

      // Verify ci.yml triggers & workflow_dispatch manual platform matrix inputs.
      final ciOn = ciDoc['on'] as YamlMap;
      final dispatchInputs =
          (ciOn['workflow_dispatch'] as YamlMap)['inputs'] as YamlMap;
      final platformOptions = List<String>.from(
        (dispatchInputs['platform'] as YamlMap)['options'] as YamlList,
      );
      expect(platformOptions, <String>[
        'all',
        'windows',
        'linux',
        'macos',
        'android',
        'ios',
        'web',
      ]);
      expect(dispatchInputs['build_mode'], isNotNull);
      expect(dispatchInputs['arch'], isNotNull);
      expect(dispatchInputs['version_override'], isNotNull);
      expect(dispatchInputs['generate_changelog'], isNotNull);

      final ciJobs = ciDoc['jobs'] as YamlMap;
      const requiredGateJobs = <String>[
        'test-rust',
        'test-flutter',
        'security-license-audit',
        'prepare-release-metadata',
      ];
      for (final jobName in requiredGateJobs) {
        expect(ciJobs.containsKey(jobName), isTrue, reason: 'Missing $jobName');
      }

      // Security gate validates cargo-deny & GPL exclusion.
      final secText = ciJobs['security-license-audit'].toString();
      expect(secText, contains('cargo-deny-action'));
      expect(secText, contains('shakmaty|chessground|python-chess|dartchess'));

      // Metadata job emits version, build_number, BUILD_VERSION.json & CHANGELOG_GENERATED.md.
      final metaJob = ciJobs['prepare-release-metadata'] as YamlMap;
      final metaOutputs = metaJob['outputs'] as YamlMap;
      expect(metaOutputs.containsKey('version'), isTrue);
      expect(metaOutputs.containsKey('build_number'), isTrue);
      expect(ciText, contains('CHANGELOG_GENERATED.md'));
      expect(ciText, contains('BUILD_VERSION.json'));
      expect(ciText, contains(r'^[0-9]+\.[0-9]+\.[0-9]+'));
      expect((ciDoc['permissions'] as YamlMap)['contents'], 'read');
      expect((releaseDoc['permissions'] as YamlMap)['contents'], 'read');
      expect(ciJobs['build-web'].toString(), contains('app/dist/web/*'));
      expect(ciJobs['build-web'].toString(), contains('chess-mastery-studio-web-site-'));

      // All 6 target platform jobs wait for all 4 gate jobs and filter on inputs.platform.
      const platformJobs = <String, String>{
        'build-web': 'web',
        'build-android': 'android',
        'build-windows': 'windows',
        'build-linux': 'linux',
        'build-macos': 'macos',
        'build-ios-unsigned': 'ios',
      };
      for (final entry in platformJobs.entries) {
        final job = ciJobs[entry.key] as YamlMap;
        final needs = List<String>.from(job['needs'] as YamlList);
        expect(needs, containsAll(requiredGateJobs));
        expect(job['if'].toString(), contains("inputs.platform == '${entry.value}'"));
        expect(job['if'].toString(), contains("inputs.platform == 'all'"));
        final stepsText = (job['steps'] as YamlList).toString();
        expect(stepsText, contains('--build-name'));
        expect(stepsText, contains('--build-number'));
        expect(stepsText, contains('upload-artifact@v4'));
      }

      // Verify Windows Inno Setup template referenced by build-windows exists cleanly.
      final issFile = File(
        '${root.path}${Platform.pathSeparator}packaging${Platform.pathSeparator}windows${Platform.pathSeparator}chess_mastery_studio.iss',
      );
      expect(issFile.existsSync(), isTrue);
      expect(issFile.readAsStringSync(), contains('Chess Mastery Studio'));

      // Verify iOS stays unsigned and free of GPL Stockfish subprocess (ADR-0002).
      final iosJobText = ciJobs['build-ios-unsigned'].toString();
      expect(iosJobText, contains('no Stockfish subprocess per ADR-0002'));
      expect(iosJobText, contains('--no-codesign'));
      expect(iosJobText, contains('UNSIGNED'));

      // Verify release.yml dispatches ci.yml cleanly and collects SHA256SUMS + release notes.
      final releaseOn = releaseDoc['on'] as YamlMap;
      final relInputs =
          (releaseOn['workflow_dispatch'] as YamlMap)['inputs'] as YamlMap;
      expect(relInputs.containsKey('tag'), isTrue);
      expect(relInputs.containsKey('platform'), isTrue);
      final releaseJobs = releaseDoc['jobs'] as YamlMap;
      expect(
        (releaseJobs['ci-gate-and-build'] as YamlMap)['uses'],
        './.github/workflows/ci.yml',
      );
      final publishText = releaseJobs['publish-release'].toString();
      expect(publishText, contains('SHA256SUMS.txt'));
      expect(publishText, contains('RELEASE_NOTES.md'));
      expect(publishText, contains('attest-build-provenance@v2'));
    },
  );
}
