import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Directory _resolveRepoRoot() {
  var dir = Directory.current.absolute;
  for (var i = 0; i < 6; i++) {
    final candidate = File(
      '${dir.path}${Platform.pathSeparator}.antigravity${Platform.pathSeparator}workspace.json',
    );
    if (candidate.existsSync()) {
      return dir;
    }
    final parent = dir.parent;
    if (parent.path == dir.path) {
      break;
    }
    dir = parent;
  }
  throw StateError(
    'Unable to locate repository root containing .antigravity/workspace.json from ${Directory.current.path}',
  );
}

FileSystemEntity? _findEntity(Directory root, String relativePath) {
  final normalized = relativePath.replaceAll('/', Platform.pathSeparator);
  final fullPath = '${root.path}${Platform.pathSeparator}$normalized';
  final file = File(fullPath);
  if (file.existsSync()) {
    return file;
  }
  final dir = Directory(fullPath);
  if (dir.existsSync()) {
    return dir;
  }
  return null;
}

void main() {
  test(
    'Subphase 16.1.1 .antigravity multi-agent manifest, contracts, 11 agents, skills, and workflows are valid',
    () {
      final root = _resolveRepoRoot();
      final manifestFile = File(
        '${root.path}${Platform.pathSeparator}.antigravity${Platform.pathSeparator}workspace.json',
      );
      expect(manifestFile.existsSync(), isTrue);

      final manifest =
          jsonDecode(manifestFile.readAsStringSync()) as Map<String, dynamic>;
      expect(manifest['schemaVersion'], '1.0.0');
      expect(manifest['workspace'], 'chessmasterystudio');

      // Contracts & workflows exist and are non-empty.
      final contracts = List<String>.from(manifest['contracts'] as List);
      for (final rel in contracts) {
        final entity = _findEntity(root, rel);
        expect(entity, isA<File>(), reason: 'Missing contract: $rel');
        expect((entity as File).readAsStringSync().trim(), isNotEmpty);
      }

      final workflows = List<String>.from(manifest['workflows'] as List);
      expect(workflows.length, greaterThanOrEqualTo(3));
      for (final rel in workflows) {
        final entity = _findEntity(root, rel);
        expect(entity, isA<File>(), reason: 'Missing workflow: $rel');
        expect((entity as File).readAsStringSync().trim(), isNotEmpty);
      }

      // Discover all skills from .agents/skills + .antigravity/skills via .agents/skills.json.
      final skillsJsonFile = File(
        '${root.path}${Platform.pathSeparator}.agents${Platform.pathSeparator}skills.json',
      );
      expect(skillsJsonFile.existsSync(), isTrue);
      final skillsConfig =
          jsonDecode(skillsJsonFile.readAsStringSync()) as Map<String, dynamic>;
      final entryPaths = (skillsConfig['entries'] as List)
          .map((e) => (e as Map<String, dynamic>)['path'] as String)
          .toList();
      expect(entryPaths, contains('.antigravity/skills'));

      final discoveredSkillNames = <String>{};
      for (final skillsRootRel in <String>[
        '.agents/skills',
        '.antigravity/skills',
      ]) {
        final dir = Directory(
          '${root.path}${Platform.pathSeparator}${skillsRootRel.replaceAll('/', Platform.pathSeparator)}',
        );
        expect(dir.existsSync(), isTrue, reason: 'Missing $skillsRootRel');
        for (final child in dir.listSync().whereType<Directory>()) {
          final skillFile = File(
            '${child.path}${Platform.pathSeparator}SKILL.md',
          );
          expect(
            skillFile.existsSync(),
            isTrue,
            reason: 'Missing SKILL.md in ${child.path}',
          );
          final text = skillFile.readAsStringSync();
          expect(text.startsWith('---'), isTrue);
          expect(text, contains('name:'));
          expect(text, contains('description:'));
          discoveredSkillNames.add(
            child.uri.pathSegments.where((s) => s.isNotEmpty).last,
          );
        }
      }

      // Verify all 11 specialist agent profiles exist, own real paths, and bind valid skills/workflows.
      final agents = (manifest['agents'] as List).cast<Map<String, dynamic>>();
      final expectedIds = <String>{
        'product-architect',
        'chess-engine',
        'learning-experience',
        'ux-ui',
        'frontend',
        'backend',
        'devops',
        'qa',
        'security',
        'performance',
        'release-management',
      };
      expect(agents.map((a) => a['id']).toSet(), expectedIds);

      for (final agent in agents) {
        final id = agent['id'] as String;
        final defPath = agent['definition'] as String;
        final defEntity = _findEntity(root, defPath);
        expect(defEntity, isA<File>(), reason: 'Missing definition for $id');
        expect((defEntity as File).readAsStringSync(), contains('`'));

        for (final alias in List<String>.from(agent['aliases'] as List)) {
          expect(
            _findEntity(root, alias),
            isA<File>(),
            reason: 'Broken alias $alias for $id',
          );
        }
        for (final owned in List<String>.from(agent['ownedPaths'] as List)) {
          expect(
            _findEntity(root, owned),
            isNotNull,
            reason: 'Broken ownedPath $owned for $id',
          );
        }
        for (final skill in List<String>.from(agent['skills'] as List)) {
          expect(
            discoveredSkillNames,
            contains(skill),
            reason: 'Unregistered skill $skill on $id',
          );
        }
        for (final wf in List<String>.from(agent['workflows'] as List)) {
          expect(
            _findEntity(root, wf),
            isA<File>(),
            reason: 'Missing workflow $wf on $id',
          );
        }
      }

      // Verify concrete repo file paths mentioned inside .antigravity/**/*.md exist on disk.
      final pathPattern = RegExp(
        r'`((?:app|crates|\.github|\.antigravity|\.agents)/[A-Za-z0-9_\-./]+\.(?:dart|rs|js|yml|yaml|toml|json|md)|test/[A-Za-z0-9_\-./]+\.dart)`',
      );
      final dotAntigravity = Directory(
        '${root.path}${Platform.pathSeparator}.antigravity',
      );
      for (final mdFile in dotAntigravity
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.md'))) {
        final content = mdFile.readAsStringSync();
        for (final match in pathPattern.allMatches(content)) {
          final relPath = match.group(1)!;
          final resolved = relPath.startsWith('test/')
              ? 'app/$relPath'
              : relPath;
          expect(
            _findEntity(root, resolved),
            isA<File>(),
            reason: 'Broken path `$relPath` in ${mdFile.path}',
          );
        }
      }
    },
  );
}
