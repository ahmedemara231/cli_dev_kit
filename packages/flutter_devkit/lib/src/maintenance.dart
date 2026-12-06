import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:pub_semver/pub_semver.dart';

import 'android_release_guidance.dart';
import 'android_upgrade_assessment.dart';
import 'flutter_guidance_data.dart'
    show flutter3502Changelog, flutter3502Revision;
import 'flutter_localization_delegate_assessment.dart';
import 'flutter_releases.dart';
import 'linux_cmake_declarations.dart';
import 'linux_desktop_assessment.dart';
import 'package_guidance_directory.dart';
import 'package_interval_manifest.dart';
import 'package_lock_evidence.dart';
import 'project.dart';
import 'sdk_guidance_capture.dart';
import 'security.dart';
import 'web_safe_area_assessment.dart';

typedef _TargetDart = ({String version, String source});
typedef _PackageSdkTarget = ({String flutter, _TargetDart? dart});
typedef CommittedBlob = ({String id, List<int> bytes});
typedef CommittedBlobReader = Future<CommittedBlob> Function(
  String path,
  int maxBytes,
);

const _pubFlutterDependencyPolicy =
    'https://github.com/dart-lang/pub/blob/'
    'eca8f8ada939be70f0be3189db31e421dd0be7fd/lib/src/pubspec.dart#L809-L832';

/// Scoped path evidence from a local worktree or committed comparison.
final class GitChangeSet {
  GitChangeSet.unavailable({required String source, required String reason})
    : this._('unavailable', const {}, const {}, source: source, reason: reason);

  GitChangeSet._(
    this.status,
    Set<String> paths,
    Set<String> currentPaths, {
    this.reason,
    this.source = 'git_worktree',
    this.base,
    this.head,
    this.worktreeDirty,
  }) : paths = Set.unmodifiable(paths),
       currentPaths = Set.unmodifiable(currentPaths);

  final String status;
  final Set<String> paths;
  final Set<String> currentPaths;
  final String? reason;
  final String source;
  final String? base;
  final String? head;
  final bool? worktreeDirty;

  Map<String, Object?> get summary => {
    'source': source,
    if (base != null) 'base': base,
    if (head != null) 'head': head,
    if (worktreeDirty != null) 'worktree_dirty': worktreeDirty,
    'status': status,
    'path_count': paths.length,
    if (reason != null) 'reason': reason,
  };
}

/// Read-only Git inventory and Flutter SDK upgrade planning.
final class MaintenanceService {
  MaintenanceService(
    this.project, {
    this.timeout = const Duration(seconds: 15),
    Map<String, String>? sdkEnvironment,
    Map<String, String>? gitEnvironment,
  }) : _sdkEnvironment = sdkEnvironment ?? Platform.environment,
       _gitEnvironment = gitEnvironment ?? Platform.environment;

  final Project project;
  final Duration timeout;
  final Map<String, String> _sdkEnvironment;
  final Map<String, String> _gitEnvironment;

  /// Inventories the selected project's changes without refreshing Git's
  /// on-disk index or examining the worktrees of submodules.
  Future<Map<String, Object?>> changes() async {
    try {
      final rootResult = await _git(['rev-parse', '--show-toplevel']);
      if (rootResult.code != 0) {
        return _unavailable('Git did not identify a readable worktree.');
      }
      final root = _singleLine(rootResult.stdout);
      if (!p.isAbsolute(root)) {
        return _unavailable('Git did not return an absolute worktree path.');
      }
      final canonicalRoot = Directory(root).resolveSymbolicLinksSync();
      if (!p.equals(canonicalRoot, project.path) &&
          !p.isWithin(canonicalRoot, project.path)) {
        return _unavailable('Git worktree does not contain the project.');
      }

      // Git can execute a configured clean/process filter while comparing
      // index and working-tree contents. Leave such a baseline unresolved.
      final filters = await _git([
        'config',
        '--name-only',
        '--get-regexp',
        r'^filter\..*\.(clean|process)$',
      ]);
      if (filters.code != 1) {
        return _unavailable(
          filters.code == 0
              ? 'Git has configured executable content filters.'
              : 'Git filter configuration could not be checked.',
        );
      }

      final result = await _git([
        'status',
        '--porcelain=v1',
        '-z',
        '--branch',
        '--ahead-behind',
        '--renames',
        '--untracked-files=all',
        '--ignore-submodules=dirty',
        '--',
        '.',
      ]);
      if (result.code != 0) {
        return _unavailable('Git status failed.', exitCode: result.code);
      }
      final (branch, upstream, entries) = _parseStatus(result.stdout);
      return {
        'status': 'available',
        'repository': canonicalRoot,
        'branch': branch,
        'upstream': upstream,
        'project_prefix': p.equals(canonicalRoot, project.path)
            ? ''
            : p.split(p.relative(project.path, from: canonicalRoot)).join('/'),
        'clean': entries.isEmpty,
        'changes': entries,
      };
    } on ProcessException {
      return _unavailable('Git could not be started.');
    } on TimeoutException {
      return _unavailable('Git inventory timed out.');
    } on FileSystemException {
      return _unavailable('The Git worktree could not be inspected.');
    } on FormatException {
      return _unavailable('Git returned an unsupported status response.');
    }
  }

  /// Converts the Git inventory to safe project-relative validation paths.
  Future<GitChangeSet> validationChanges() async {
    final inventory = await changes();
    if (inventory['status'] != 'available') {
      return GitChangeSet._(
        'unavailable',
        {},
        {},
        reason: inventory['evidence'] as String?,
      );
    }
    return _scopedChanges(
      inventory['project_prefix'] as String,
      inventory['changes'] as List<Map<String, Object?>>,
    );
  }

  /// Observes the local commit and scoped worktree state for graph provenance.
  Future<({String status, String? head})> graphRevision() async {
    try {
      final head = await _resolveCommit('HEAD');
      if (head == null) return (status: 'unavailable', head: null);
      final inventory = await changes();
      if (inventory['status'] != 'available') {
        return (status: 'unavailable', head: head);
      }
      if (await _resolveCommit('HEAD') != head) {
        return (status: 'changed', head: null);
      }
      return (
        status: inventory['clean'] == true ? 'clean' : 'dirty',
        head: head,
      );
    } on ProcessException {
      return (status: 'unavailable', head: null);
    } on TimeoutException {
      return (status: 'unavailable', head: null);
    } on FormatException {
      return (status: 'unavailable', head: null);
    }
  }

  /// Compares an exact local commit to the observed HEAD commit, without
  /// reading file contents or combining uncommitted paths into the range.
  Future<GitChangeSet> committedChanges(String base) async {
    if (!_commitId.hasMatch(base)) {
      throw const FormatException('Provide a full Git commit ID for --base.');
    }
    final normalizedBase = base.toLowerCase();
    GitChangeSet unavailable(String reason, {String? head}) => GitChangeSet._(
      'unavailable',
      {},
      {},
      source: 'git_commit_range',
      reason: reason,
      base: normalizedBase,
      head: head,
    );
    final inventory = await changes();
    if (inventory['status'] != 'available') {
      return unavailable(inventory['evidence'] as String);
    }
    try {
      final head = await _resolveCommit('HEAD');
      if (head == null) return unavailable('Git HEAD has no readable commit.');
      final start = await _resolveCommit(normalizedBase);
      if (start == null || start != normalizedBase) {
        return unavailable(
          'The requested local base commit is unavailable.',
          head: head,
        );
      }
      final diff = await _git([
        '--no-replace-objects',
        'diff',
        '--no-ext-diff',
        '--no-textconv',
        '--no-relative',
        '--name-status',
        '-z',
        '--find-renames',
        '--ignore-submodules=dirty',
        start,
        head,
        '--',
        '.',
      ]);
      if (diff.code != 0) {
        return unavailable(
          'Git could not compare the committed trees.',
          head: head,
        );
      }
      final scope = _scopedChanges(
        inventory['project_prefix'] as String,
        _parseNameStatus(diff.stdout),
      );
      final changedHead = await _resolveCommit('HEAD') != head;
      final reasons = [
        if (scope.reason != null) scope.reason!,
        if (changedHead) 'Git HEAD changed during the comparison.',
      ];
      return GitChangeSet._(
        reasons.isEmpty ? 'available' : 'partial',
        scope.paths,
        scope.currentPaths,
        source: 'git_commit_range',
        base: start,
        head: head,
        worktreeDirty: inventory['clean'] != true,
        reason: reasons.isEmpty ? null : reasons.join(' '),
      );
    } on ProcessException {
      return unavailable('Git could not be started for the commit comparison.');
    } on TimeoutException {
      return unavailable('Git commit comparison timed out.');
    } on FormatException {
      return unavailable(
        'Git returned an unsupported commit comparison response.',
      );
    }
  }

  Future<String?> _resolveCommit(String revision) async {
    final result = await _git([
      '--no-replace-objects',
      'rev-parse',
      '--verify',
      '--end-of-options',
      '$revision^{commit}',
    ]);
    if (result.code != 0) return null;
    final id = _singleLine(result.stdout);
    return _commitId.hasMatch(id) ? id : null;
  }

  static final _commitId = RegExp(
    r'^(?:[0-9a-fA-F]{40}|[0-9a-fA-F]{64})(?![\s\S])',
  );

  /// Opens a read-only blob reader rooted at an exact local project commit.
  Future<CommittedBlobReader> committedBlobReader(String revision) async {
    const unavailable = FormatException(
      'Expected an available full Git commit ID.',
    );
    final commit = revision.toLowerCase();
    if (!_commitId.hasMatch(commit) || await _resolveCommit(commit) != commit) {
      throw unavailable;
    }
    final rootResult = await _git([
      'rev-parse',
      '--show-toplevel',
    ], maxBytes: 4096);
    final rootPath = _singleLine(rootResult.stdout);
    if (rootResult.code != 0 || !p.isAbsolute(rootPath)) throw unavailable;
    final root = Directory(rootPath).resolveSymbolicLinksSync();
    final atRoot = p.equals(root, project.path);
    if (!atRoot && !p.isWithin(root, project.path)) throw unavailable;
    final scope = atRoot
        ? ''
        : p.split(p.relative(project.path, from: root)).join('/');
    if (scope.isNotEmpty) {
      validateRelativePath(scope);
    }
    return (relative, maxBytes) async {
      validateRelativePath(relative);
      final path = atRoot ? relative : '$scope/$relative';
      const invalid = FormatException(
        'Expected an exact regular blob in the selected commit.',
      );
      final listing = await _git([
        '--no-replace-objects',
        '--literal-pathspecs',
        'ls-tree',
        '--full-tree',
        '-z',
        commit,
        '--',
        path,
      ], maxBytes: 4096);
      final entry = utf8.decode(listing.stdout).split('\u0000');
      if (listing.code != 0 || entry.length != 2 || entry.last.isNotEmpty) {
        throw invalid;
      }
      final parts = entry.first.split('\t');
      if (parts.length != 2 || parts.last != path) throw invalid;
      final fields = parts.first.split(' ');
      if (fields.length != 3 ||
          !const {'100644', '100755'}.contains(fields.first) ||
          fields[1] != 'blob' ||
          !_commitId.hasMatch(fields.last)) {
        throw invalid;
      }
      final id = fields.last;
      final blob = await _git([
        '--no-replace-objects',
        'cat-file',
        'blob',
        id,
      ], maxBytes: maxBytes);
      if (blob.code != 0) throw invalid;
      final hash = id.length == 40 ? sha1 : sha256;
      final objectBytes =
          (BytesBuilder(copy: false)
                ..add(ascii.encode('blob ${blob.stdout.length}\u0000'))
                ..add(blob.stdout))
              .takeBytes();
      if (hash.convert(objectBytes).toString() != id) throw invalid;
      return (id: id, bytes: blob.stdout);
    };
  }

  GitChangeSet _scopedChanges(
    String prefix,
    List<Map<String, Object?>> entries,
  ) {
    final paths = <String>{};
    final currentPaths = <String>{};
    var incomplete = false;

    void record(
      Map<String, Object?> entry,
      String key, {
      required bool current,
    }) {
      final path = entry[key] as String;
      if (prefix.isNotEmpty && !path.startsWith('$prefix/')) return;
      final relative = prefix.isEmpty
          ? path
          : path.substring(prefix.length + 1);
      if (entry.containsKey('${key}_bytes_base64')) {
        incomplete = true;
        return;
      }
      try {
        validateRelativePath(relative);
      } on FormatException {
        incomplete = true;
        return;
      }
      paths.add(relative);
      if (current) currentPaths.add(relative);
    }

    for (final entry in entries) {
      final index = entry['index_status'];
      final worktree = entry['worktree_status'];
      if (entry['conflicted'] == true) incomplete = true;
      record(entry, 'path', current: index != 'D' && worktree != 'D');
      if (index == 'R' || worktree == 'R') {
        record(entry, 'original_path', current: false);
      }
    }
    return GitChangeSet._(
      incomplete ? 'partial' : 'available',
      paths,
      currentPaths,
      reason: incomplete
          ? 'Some Git changes are conflicted or have unsupported paths.'
          : null,
    );
  }

  /// Plans review and verification. A Flutter CLI invocation can refresh
  /// engine metadata or bootstrap tools, even with --version and --machine.
  /// Use existing, explicitly labeled cache evidence to avoid those effects.
  Future<Map<String, Object?>> upgradePlan({
    required String mode,
    String? target,
    String? releaseArchive,
    String? releaseBaseline,
    String releaseArchitecture = 'x64',
    String releasePlatform = 'linux',
    String? dartArchive,
    List<String> sdkGuidance = const [],
    String? sdkGuidanceDirectory,
    ({String listing, String from, String to, List<String> guidance})?
    packageRange,
    String? packageIntervals,
    String? candidateLockfile,
    String? packageGuidanceDirectory,
  }) async {
    if (!const {'safe', 'modernize', 'full'}.contains(mode)) {
      throw const FormatException(
        'Upgrade mode must be safe, modernize or full.',
      );
    }
    if (target != null && !_versionPattern.hasMatch(target)) {
      throw const FormatException(
        'Provide a Flutter target version, such as 3.50.1.',
      );
    }
    if (releaseArchive == null &&
        (releaseBaseline != null ||
            releaseArchitecture != 'x64' ||
            releasePlatform != 'linux' ||
            dartArchive != null ||
            sdkGuidance.isNotEmpty ||
            sdkGuidanceDirectory != null)) {
      throw const FormatException(
        'Archive baseline, architecture and platform require a release archive.',
      );
    }
    if (releaseArchive != null && target == null) {
      throw const FormatException(
        'Provide an explicit target with a release archive.',
      );
    }
    if ((packageRange != null || packageIntervals != null) && target == null) {
      throw const FormatException(
        'Provide an explicit Flutter target with a package interval.',
      );
    }
    if (packageRange != null && packageIntervals != null) {
      throw const FormatException(
        '--package-intervals cannot be combined with single-interval options.',
      );
    }
    if (candidateLockfile != null) {
      if (target == null) {
        throw const FormatException(
          'Provide an explicit Flutter target with a candidate lockfile.',
        );
      }
      _validateCandidateLockfilePath(candidateLockfile);
    }
    if (packageGuidanceDirectory != null &&
        (candidateLockfile == null ||
            packageRange != null ||
            packageIntervals != null)) {
      throw const FormatException(
        'Use --package-guidance-directory with a candidate lockfile and no explicit package interval.',
      );
    }
    final pubspecFile = File(project.resolve('pubspec.yaml'));
    final pubspec = pubspecFile.existsSync()
        ? readYamlObject(pubspecFile)
        : null;
    final environment = pubspec?['environment'];
    if (environment != null && environment is! Map<String, dynamic>) {
      throw const FormatException(
        'pubspec.yaml environment must be a mapping.',
      );
    }
    final constraints = <String, String>{};
    if (environment is Map<String, dynamic>) {
      for (final key in ['sdk', 'flutter']) {
        if (!environment.containsKey(key)) continue;
        final value = environment[key];
        if (value is! String || value.trim().isEmpty) {
          throw FormatException(
            'pubspec.yaml environment.$key must be a constraint string.',
          );
        }
        constraints[key] = value;
      }
    }
    final sdk = flutterSdkEvidence();
    final releaseEvidence = releaseArchive == null
        ? null
        : _archiveEvidence(
            releaseArchive,
            target!,
            releaseBaseline: releaseBaseline,
            releaseArchitecture: releaseArchitecture,
            releasePlatform: releasePlatform,
            dartArchive: dartArchive,
            sdkGuidance: sdkGuidance,
            sdkGuidanceDirectory: sdkGuidanceDirectory,
            cachedVersion: sdk['flutter_version'] as String?,
          );
    final targetSdk = target == null
        ? null
        : (
            flutter: target,
            dart: _targetDartEvidence(target, sdk, releaseEvidence),
          );
    final platforms = _platforms();
    final lockfileStatus = _nativeDeclaration(PackageLockEvidence.path);
    final selectedPackageRange = packageRange == null
        ? null
        : SdkGuidanceCapture.inspectPubPackageRange(
            project,
            packageRange.listing,
            from: packageRange.from,
            to: packageRange.to,
            guidance: packageRange.guidance,
            allowDescending: true,
            includeTargetSdkConstraints: true,
          );
    final manifest = packageIntervals == null
        ? null
        : PackageIntervalManifest.load(project, packageIntervals);
    final crossesFlutter350 = _crossesFlutter350Transition(releaseEvidence);
    final localizationDelegateSource = _localizationDelegateSource(
      releaseEvidence,
    );
    final guidance = releaseEvidence?['release_guidance'] as Map?;
    final selectedArchives =
        (guidance?['selected_pub_package_archives'] as List?)
            ?.cast<Map<String, Object?>>();
    final lockfile =
        crossesFlutter350 ||
            selectedArchives != null ||
            selectedPackageRange != null ||
            manifest != null ||
            candidateLockfile != null
        ? PackageLockEvidence.observe(project, lockfileStatus)
        : null;
    final candidate = candidateLockfile == null
        ? null
        : _observeCandidateLockfile(candidateLockfile);
    final androidPolicy = target == null
        ? null
        : AndroidReleaseGuidance.forVersion(target);
    final androidSource = _targetNativeSource(
      releaseEvidence,
      'android_toolchain_range',
      target,
    );
    final xcodeSource = _targetNativeSource(
      releaseEvidence,
      'xcode_toolchain_range',
      target,
    );
    final cocoaPodsSource = _targetNativeSource(
      releaseEvidence,
      'cocoapods_toolchain_range',
      target,
    );
    final visualStudioSource = _targetNativeSource(
      releaseEvidence,
      'visual_studio_toolchain_range',
      target,
    );
    final linuxDesktopSource = _targetNativeSource(
      releaseEvidence,
      'linux_desktop_toolchain_range',
      target,
    );
    final applePlatforms = [
      for (final entry in platforms)
        if (const {'ios', 'macos'}.contains(entry['platform']) &&
            entry['status'] != 'path_unverified')
          entry['platform'] as String,
    ];
    final web = platforms
        .where((entry) => entry['platform'] == 'web')
        .firstOrNull;
    final assessments = [
      if (crossesFlutter350)
        _designPackageAssessment(pubspec, releaseEvidence!, lockfile!),
      if (crossesFlutter350 && web != null)
        flutterWebSafeAreaAssessment(
          project,
          pathStatus: web['status'] == 'path_unverified'
              ? 'path_unverified'
              : _nativeDeclaration(webViewportDocument),
          capturedSource: _webSafeAreaGuide(guidance),
        ),
      if (localizationDelegateSource != null)
        flutterLocalizationDelegateAssessment(
          pubspec,
          capturedSource: localizationDelegateSource,
        ),
      if (selectedArchives != null)
        _publicPackageArchiveAssessment(selectedArchives, lockfile!),
      if (selectedPackageRange != null)
        _publicPackageRangeAssessment(
          selectedPackageRange,
          lockfile!,
          candidate,
          targetSdk!,
        ),
      if (manifest != null)
        _publicPackageIntervalsAssessment(
          manifest,
          lockfile!,
          candidate,
          targetSdk!,
        ),
      if (candidate != null && selectedPackageRange == null && manifest == null)
        _candidateLockfileAssessment(
          lockfile!,
          candidate,
          targetSdk!,
          directory: packageGuidanceDirectory,
        ),
      if (androidPolicy != null &&
          (target == '3.50.1' || androidSource != null) &&
          platforms.any((entry) => entry['platform'] == 'android'))
        flutterAndroidAssessment(
          project,
          androidPolicy,
          capturedSource: androidSource,
        ),
      if (xcodeSource != null && applePlatforms.isNotEmpty)
        {
          'id': 'xcode_toolchain',
          'classification': 'toolchain',
          'status': 'policy_captured',
          'platforms': applePlatforms,
          'captured_source': xcodeSource,
          'runtime_status': 'pending',
          'verification': const {
            'installed_xcode': 'pending',
            'effective_sdk': 'pending',
            'signing': 'pending',
            'native_builds': 'pending',
          },
        },
      if (cocoaPodsSource != null && applePlatforms.isNotEmpty)
        {
          'id': 'cocoapods_toolchain',
          'classification': 'toolchain',
          'status': 'policy_captured',
          'platforms': applePlatforms,
          'captured_source': cocoaPodsSource,
          'declarations': [
            for (final platform in applePlatforms)
              {
                'platform': platform,
                'podfile': _nativeDeclaration('$platform/Podfile'),
                'podfile_lock': _nativeDeclaration('$platform/Podfile.lock'),
              },
          ],
          'runtime_status': 'pending',
          'verification': const {
            'effective_dependency_manager': 'pending',
            'installed_cocoapods': 'pending',
            'swift_package_manager': 'pending',
            'native_builds': 'pending',
          },
        },
      if (visualStudioSource != null &&
          platforms.any(
            (entry) =>
                entry['platform'] == 'windows' &&
                entry['status'] != 'path_unverified',
          ))
        {
          'id': 'visual_studio_toolchain',
          'classification': 'toolchain',
          'status': 'policy_captured',
          'platforms': ['windows'],
          'captured_source': visualStudioSource,
          'runtime_status': 'pending',
          'verification': const {
            'installed_visual_studio': 'pending',
            'installed_windows_sdk': 'pending',
            'effective_cmake_generator': 'pending',
            'native_builds': 'pending',
          },
        },
      if (linuxDesktopSource != null &&
          platforms.any(
            (entry) =>
                entry['platform'] == 'linux' &&
                entry['status'] != 'path_unverified',
          ))
        flutterLinuxDesktopAssessment(
          project,
          pathStatus: _nativeDeclaration(linuxCmakeDocument),
          capturedSource: linuxDesktopSource,
        ),
    ];
    final git = await changes();
    return {
      'status': 'partial',
      'mode': mode,
      if (target != null) 'target': target,
      'host': Platform.operatingSystem,
      'sdk': sdk,
      if (releaseEvidence != null) 'release_archive': releaseEvidence,
      if (assessments.isNotEmpty) 'migration_assessments': assessments,
      'pubspec_present': pubspec != null,
      'constraints': constraints,
      if (target != null)
        'target_constraints': _targetConstraints(
          constraints,
          target,
          targetSdk?.dart,
        ),
      'lockfile_present': lockfileStatus == 'present',
      'lockfile_status': lockfileStatus,
      'platforms': platforms,
      'git': git,
      'steps': [
        if (target == null)
          _step(
            'select_target',
            'required',
            'Select an explicit target Flutter release.',
          ),
        if (sdk['status'] != 'cached' ||
            sdk['matches_project_version_pin'] == false)
          _step(
            'detect_sdk',
            'required',
            'Identify the project-pinned or active Flutter SDK.',
          ),
        if (git['clean'] != true)
          _step(
            'preserve_worktree',
            'required',
            'Preserve the project worktree before preparing changes.',
          ),
        _step(
          'release_evidence',
          'required',
          'Collect official guidance for the intervening Flutter and bundled Dart releases.',
        ),
        _step(
          'dependency_compatibility',
          'required',
          'Verify target SDK constraints and dependency resolvability.',
        ),
        _step(
          'baseline_checks',
          'required',
          'Record analyzer and test results on the current pinned toolchain.',
        ),
        if (platforms.isNotEmpty)
          _step(
            'native_compatibility',
            'required',
            'Review detected platform targets and applicable native toolchain requirements.',
          ),
        if (mode != 'safe')
          _step(
            'modernizations',
            'optional',
            'Review compatible deprecations and deterministic Dart fix candidates.',
          ),
        if (mode == 'full')
          _step(
            'extended_audit',
            'optional',
            'Review profile, templates, skills, architecture and test coverage for compatibility.',
          ),
        _step(
          'review_migration',
          'required',
          'Review required changes and an isolated migration plan with recovery steps.',
        ),
        _step(
          'target_verification',
          'required',
          'Run analyzer, tests and supported builds with the pinned target toolchain.',
        ),
      ],
    };
  }

  Map<String, Object?>? _targetNativeSource(
    Map<String, Object?>? archive,
    String range,
    String? target,
  ) {
    final guidance = archive?['release_guidance'];
    if (guidance is! Map) return null;
    if (guidance[range] case {'releases': final List rows}) {
      for (final row in rows) {
        if (row
            case {
              'flutter_version': final String version,
              'captured_source': final Map<String, Object?> source,
            }
            when version == target) {
          return source;
        }
      }
    }
    return null;
  }

  Map<String, Object?> packageLockfileChanges(String candidateLockfile) {
    _validateCandidateLockfilePath(candidateLockfile);
    final baseline = PackageLockEvidence.observe(
      project,
      _nativeDeclaration(PackageLockEvidence.path),
    );
    return baseline.compareWith(_observeCandidateLockfile(candidateLockfile));
  }

  void _validateCandidateLockfilePath(String relative) {
    const invalidPath = FormatException(
      'Provide a safe project-relative candidate lockfile path.',
    );
    if (containsRecognizedCredential(relative)) throw invalidPath;
    try {
      validateRelativePath(relative);
    } on FormatException {
      throw invalidPath;
    }
  }

  PackageLockEvidence _observeCandidateLockfile(String relative) =>
      PackageLockEvidence.observe(
        project,
        _nativeDeclaration(relative),
        relativePath: relative,
      );

  String _nativeDeclaration(String relative) {
    try {
      final path = project.resolve(relative);
      return switch (FileSystemEntity.typeSync(path, followLinks: false)) {
        FileSystemEntityType.file => 'present',
        FileSystemEntityType.notFound when _absent(File(path)) => 'absent',
        _ => 'unavailable',
      };
    } on FormatException {
      return 'unavailable';
    } on FileSystemException {
      return 'unavailable';
    }
  }

  Map<String, Object?> _archiveEvidence(
    String snapshot,
    String target, {
    required String? releaseBaseline,
    required String releaseArchitecture,
    required String releasePlatform,
    required String? dartArchive,
    required List<String> sdkGuidance,
    required String? sdkGuidanceDirectory,
    required String? cachedVersion,
  }) {
    final baseline = releaseBaseline ?? cachedVersion;
    if (baseline == null) {
      project.resolve(snapshot);
      if (dartArchive != null) project.resolve(dartArchive);
      for (final path in sdkGuidance) {
        project.resolve(path);
      }
      return {
        'status': 'blocked',
        'path': snapshot,
        'reason': 'Identify the stable baseline with --from or an installed Flutter cache.',
      };
    }
    final evidence = FlutterReleaseCatalog(project).inspect(
      snapshot,
      from: baseline,
      to: target,
      architecture: releaseArchitecture,
      platform: releasePlatform,
      dartArchive: dartArchive,
      guidance: sdkGuidance,
      guidanceDirectory: sdkGuidanceDirectory,
    );
    return {
      ...evidence,
      'baseline_source': releaseBaseline == null ? 'sdk_cache' : 'explicit',
      if (releaseBaseline != null && cachedVersion != null)
        'matches_cached_sdk': evidence['from'] == cachedVersion,
    };
  }

  Map<String, Object?> _targetConstraints(
    Map<String, String> constraints,
    String target,
    _TargetDart? dart,
  ) {
    return {
      'status': 'constraint_review',
      'checks': [
        _constraintCheck(
          'flutter',
          constraints['flutter'],
          target,
          'explicit_target',
        ),
        _constraintCheck(
          'sdk',
          constraints['sdk'],
          dart?.version,
          dart?.source,
        ),
      ],
      'dependency_resolution': 'pending',
      'evidence': 'Compares declared version ranges only. Resolve the lockfile with the target SDK to verify dependencies.',
    };
  }

  _TargetDart? _targetDartEvidence(
    String target,
    Map<String, Object?> sdk,
    Map<String, Object?>? releaseEvidence,
  ) {
    if (releaseEvidence == null) {
      final version = sdk['bundled_dart_version'];
      return sdk['status'] == 'cached' &&
              sdk['flutter_version'] == target &&
              version is String
          ? (version: version, source: 'matching_sdk_cache')
          : null;
    }
    final rows = releaseEvidence['releases'];
    if (rows is! List<Map<String, Object?>>) return null;
    final targetRows = rows.where(
      (row) =>
          row['version'] == target &&
          row['architecture'] == releaseEvidence['architecture'],
    );
    if (targetRows.length != 1) return null;
    final version = targetRows.single['dart_sdk_version'];
    return version is String
        ? (version: version, source: 'local_release_archive')
        : null;
  }

  Map<String, Object?> _constraintCheck(
    String field,
    String? constraint,
    String? targetVersion,
    String? source,
  ) {
    String status;
    if (constraint == null) {
      status = 'not_declared';
    } else {
      try {
        final declared = VersionConstraint.parse(constraint);
        status = targetVersion == null
            ? 'target_version_unavailable'
            : declared.allows(Version.parse(targetVersion))
            ? 'allows_declared_constraint'
            : 'outside_declared_constraint';
      } on FormatException {
        status = 'invalid_constraint';
      }
    }
    return {
      'field': field,
      'status': status,
      if (targetVersion != null) 'target_version': targetVersion,
      if (source != null) 'version_source': source,
    };
  }

  bool _crossesFlutter350Transition(Map<String, Object?>? evidence) {
    final rows = evidence?['releases'];
    if (rows is! List) return false;
    return rows.cast<Map>().any(
      (row) =>
          row['version'] == '3.50.0' &&
          const {'target', 'intervening'}.contains(row['role']),
    );
  }

  Map<String, Object?>? _webSafeAreaGuide(Map? guidance) {
    final range = guidance?['flutter_migration_range'] as Map?;
    final releases = (range?['releases'] as List?)?.cast<Map>();
    final release = releases
        ?.where((row) => row['flutter_version'] == '3.50.0')
        .firstOrNull;
    final guides = (release?['linked_guides'] as List?)?.cast<Map>();
    return guides
            ?.where(
              (guide) =>
                  guide['id'] == 'viewport-fit-cover-safe-area' &&
                  guide['status'] == 'captured',
            )
            .firstOrNull?['source']
        as Map<String, Object?>?;
  }

  Map<String, Object?>? _localizationDelegateSource(
    Map<String, Object?>? archive,
  ) {
    const version = '3.50.2';
    const finding = 'flutter_3502_standalone_ui_localizations';
    if (archive == null || archive['to'] != version) return null;
    final targets = (archive['releases'] as List?)?.whereType<Map>().where(
      (row) => row['version'] == version && row['role'] == 'target',
    );
    if (targets == null ||
        targets.length != 1 ||
        targets.single['revision'] != flutter3502Revision) {
      return null;
    }
    final guidance = archive['release_guidance'] as Map?;
    final release = (guidance?['flutter'] as List?)
        ?.whereType<Map>()
        .where((row) => row['version'] == version)
        .firstOrNull;
    if (release
        case {
          'source_review': {
            'patch_line_review': {
              'status': 'verified',
              'source': final Map<String, Object?> source,
              'findings': final List findings,
            },
          },
        }
        when source['sha256'] == flutter3502Changelog.sha256) {
      if (findings.whereType<Map>().any(
        (item) =>
            item['id'] == finding &&
            (item['lines'] as List?)?.contains(38) == true,
      )) {
        return {
          ...source,
          'revision': flutter3502Revision,
          'finding_id': finding,
          'line': 38,
        };
      }
    }
    return null;
  }

  Map<String, Object?> _designPackageAssessment(
    Map<String, dynamic>? pubspec,
    Map<String, Object?> releaseEvidence,
    PackageLockEvidence lockfile,
  ) {
    const packages = {
      'material_ui': (
        legacy: 'package:flutter/material.dart',
        replacement: 'package:material_ui/material_ui.dart',
      ),
      'cupertino_ui': (
        legacy: 'package:flutter/cupertino.dart',
        replacement: 'package:cupertino_ui/cupertino_ui.dart',
      ),
    };
    final observed = ProjectChecks(project)
        .dartPackageImports({for (final pair in packages.values) pair.legacy});
    final dependencies = pubspec?['dependencies'];
    final overrides = pubspec?['dependency_overrides'];
    final guidance = releaseEvidence['release_guidance'] as Map;
    final packageRange = guidance['package_range'] as Map;
    final releases = (packageRange['releases'] as List).cast<Map>();
    return {
      'id': 'flutter_3_50_design_packages',
      'classification': 'review_deprecated_imports',
      'source_url': 'https://docs.flutter.dev/release/breaking-changes/material-ui-and-cupertino-ui',
      'source_checked_on': '2026-11-30',
      'status': (observed['skipped'] as List).isEmpty ? 'observed' : 'partial',
      'imports': observed,
      'lockfile': lockfile.report(),
      'packages': [
        for (final entry in packages.entries)
          {
            'name': entry.key,
            'legacy_uri': entry.value.legacy,
            'standalone_uri': entry.value.replacement,
            'runtime_dependency_declared':
                dependencies is Map && dependencies.containsKey(entry.key),
            'locked_package': lockfile.package(
              entry.key,
              releases.where((row) => row['package'] == entry.key),
            ),
            'released_version_checks': [
              for (final row in releases.where(
                (row) => row['package'] == entry.key,
              ))
                _checkPackageRelease(entry.key, row, dependencies, overrides),
            ],
          },
      ],
      'limitations': [
        'Evidence covers parsed directives in lib, test and integration_test.',
        'The lockfile describes recorded versions. Changelog association '
            'uses the recorded package name, version and source.',
        'Deprecation is a migration review item. Project compatibility and public API boundary checks require further evidence.',
      ],
    };
  }

  Map<String, Object?> _publicPackageArchiveAssessment(
    List<Map<String, Object?>> archives,
    PackageLockEvidence lockfile,
  ) => {
    'id': 'public_package_archives',
    'classification': 'dependency_evidence',
    'status': lockfile.status == 'observed' ? 'observed' : 'partial',
    'lockfile': lockfile.report(),
    'packages': archives.map((capture) {
      final name = capture['package'] as String;
      final version = capture['version'] as String;
      final archive = capture['archive'] as Map;
      final match = lockfile.pubPackageMatch(
        name,
        version,
        expectedArchiveDigest: archive['sha256'] as String,
      );
      return {
        'name': name,
        'captured_version': version,
        ...match,
        if (match['status'] == 'matched')
          'changelog_status': capture['changelog_status'],
      };
    }).toList(),
    'target_resolution': 'pending',
    'compatibility_status': 'pending',
  };

  Map<String, Object?> _publicPackageRangeAssessment(
    Map<String, Object?> range,
    PackageLockEvidence lockfile,
    PackageLockEvidence? candidate,
    _PackageSdkTarget targetSdk,
  ) {
    final endpoints = _packageIntervalEndpoints(
      range,
      lockfile,
      candidate,
      targetSdk,
    );
    final target = endpoints['candidate'] as Map<String, Object?>?;
    final comparison = candidate == null
        ? null
        : _attachPackageIntervalEvidence(lockfile.compareWith(candidate), [
            endpoints,
          ]);
    return {
      'id': 'public_package_release_interval',
      'classification': 'dependency_evidence',
      'status': endpoints['status'],
      'lockfile': lockfile.report(),
      'baseline': endpoints['baseline'],
      if (candidate != null && target != null)
        'candidate': {'lockfile': candidate.report(), ...target},
      if (comparison != null) 'lockfile_changes': comparison,
      'range': range,
      'target_dart_constraint_check': endpoints['target_dart_constraint_check'],
      'target_flutter_constraint_check':
          endpoints['target_flutter_constraint_check'],
      'lockfile_sdk_constraints': _lockfileSdkConstraints(
        lockfile,
        candidate,
        targetSdk,
      ),
      'target_resolution': 'pending',
      'compatibility_status': 'pending',
    };
  }

  Map<String, Object?> _candidateLockfileAssessment(
    PackageLockEvidence baseline,
    PackageLockEvidence candidate,
    _PackageSdkTarget targetSdk, {
    String? directory,
  }) {
    final comparison = baseline.compareWith(candidate);
    final selection = directory == null
        ? null
        : PackageGuidanceDirectory.load(project, directory, comparison);
    final intervals = <Map<String, Object?>>[];
    for (final range in selection?.ranges ?? const <Map<String, Object?>>[]) {
      final endpoints = _packageIntervalEndpoints(
        range,
        baseline,
        candidate,
        targetSdk,
      );
      final exact = [endpoints['baseline'], endpoints['candidate']].every(
        (endpoint) =>
            endpoint is Map &&
            endpoint['match_basis'] == 'source_version_digest',
      );
      intervals.add({
        ...endpoints,
        'association_status': exact ? 'verified' : 'unverified',
      });
    }
    _attachPackageIntervalEvidence(comparison, [
      for (final interval in intervals)
        if (interval['association_status'] == 'verified') interval,
    ]);
    final hasGaps =
        selection?.report['status'] == 'partial' ||
        intervals.any(
          (interval) =>
              interval['status'] != 'observed' ||
              interval['association_status'] != 'verified',
        );
    return {
      'id': 'candidate_package_lockfile_comparison',
      'classification': 'dependency_evidence',
      'status': hasGaps ? 'partial' : comparison['status'],
      'lockfile_changes': comparison,
      if (selection != null) ...{
        'package_guidance_selection': selection.report,
        'intervals': intervals,
      },
      'lockfile_sdk_constraints': _lockfileSdkConstraints(
        baseline,
        candidate,
        targetSdk,
      ),
      'target_resolution': 'pending',
      'compatibility_status': 'pending',
    };
  }

  Map<String, Object?> _publicPackageIntervalsAssessment(
    PackageIntervalManifest manifest,
    PackageLockEvidence lockfile,
    PackageLockEvidence? candidate,
    _PackageSdkTarget targetSdk,
  ) {
    final packages = <String>{};
    final intervals = <Map<String, Object?>>[];
    for (final interval in manifest.intervals) {
      final range = SdkGuidanceCapture.inspectPubPackageRange(
        project,
        interval.listing,
        from: interval.from,
        to: interval.to,
        guidance: interval.guidance,
        allowDescending: true,
        includeTargetSdkConstraints: true,
      );
      if (!packages.add(range['package'] as String)) {
        throw const FormatException(
          'Provide at most one interval for each public package.',
        );
      }
      intervals.add(
        _packageIntervalEndpoints(range, lockfile, candidate, targetSdk),
      );
    }
    return {
      'id': 'public_package_release_intervals',
      'classification': 'dependency_evidence',
      'status': intervals.every((entry) => entry['status'] == 'observed')
          ? 'observed'
          : 'partial',
      'manifest': {'path': manifest.path, 'sha256': manifest.sha256},
      'lockfile': lockfile.report(),
      'intervals': intervals,
      'lockfile_sdk_constraints': _lockfileSdkConstraints(
        lockfile,
        candidate,
        targetSdk,
      ),
      if (candidate != null) ...{
        'candidate_lockfile': candidate.report(),
        'lockfile_changes': _attachPackageIntervalEvidence(
          lockfile.compareWith(candidate),
          intervals,
        ),
      },
      'target_resolution': 'pending',
      'compatibility_status': 'pending',
    };
  }

  Map<String, Object?> _packageIntervalEndpoints(
    Map<String, Object?> range,
    PackageLockEvidence lockfile,
    PackageLockEvidence? candidate,
    _PackageSdkTarget targetSdk,
  ) {
    final releases = (range['releases'] as List).cast<Map>();
    final name = range['package'] as String;

    Map<String, Object?> matchEndpoint(
      String version,
      PackageLockEvidence evidence,
    ) {
      final release = releases.firstWhere((row) => row['version'] == version);
      if (release['metadata_status'] != 'available') {
        return {'status': 'metadata_unavailable'};
      }
      final digest = (release['archive'] as Map?)?['sha256'] as String?;
      final match = evidence.pubPackageMatch(
        name,
        version,
        expectedArchiveDigest: digest,
      );
      return {
        ...match,
        if (match['status'] == 'matched')
          'match_basis': digest == null
              ? 'source_version'
              : 'source_version_digest',
      };
    }

    final baseline = matchEndpoint(range['from'] as String, lockfile);
    final target = candidate == null
        ? null
        : matchEndpoint(range['to'] as String, candidate);
    final declaration = range['target_dart_constraint'] as Map<String, Object?>;
    return {
      'status':
          range['status'] == 'available' &&
              baseline['status'] == 'matched' &&
              (target == null || target['status'] == 'matched')
          ? 'observed'
          : 'partial',
      'baseline': baseline,
      if (target != null) 'candidate': target,
      'range': range,
      'target_dart_constraint_check': {
        ..._constraintCheck(
          'sdk',
          declaration['constraint'] as String?,
          targetSdk.dart?.version,
          targetSdk.dart?.source,
        ),
        if (declaration['status'] != 'declared')
          'status': declaration['status'],
        'package_version': range['to'],
      },
      'target_flutter_constraint_check': _packageFlutterConstraintCheck(
        range['target_flutter_constraint'] as Map<String, Object?>,
        range['to'] as String,
        targetSdk.flutter,
      ),
    };
  }

  Map<String, Object?> _packageFlutterConstraintCheck(
    Map<String, Object?> declaration,
    String packageVersion,
    String flutterVersion,
  ) {
    final evidence = {
      'field': 'flutter',
      'package_version': packageVersion,
      'target_version': flutterVersion,
      'version_source': 'explicit_target',
    };
    if (declaration['status'] != 'declared') {
      return {...evidence, 'status': declaration['status']};
    }
    final constraint = VersionConstraint.parse(
      declaration['constraint'] as String,
    );
    final effective = constraint is VersionRange
        ? VersionRange(min: constraint.min, includeMin: constraint.includeMin)
        : constraint;
    return {
      ...evidence,
      'status': effective.allows(Version.parse(flutterVersion))
          ? 'allows_effective_constraint'
          : 'outside_effective_constraint',
      'effective_constraint': effective.toString(),
      if (constraint is VersionRange && constraint.max != null)
        'declared_upper_bound_ignored': true,
      'policy_source': _pubFlutterDependencyPolicy,
    };
  }

  Map<String, Object?> _lockfileSdkConstraints(
    PackageLockEvidence baseline,
    PackageLockEvidence? candidate,
    _PackageSdkTarget targetSdk,
  ) {
    Map<String, Object?> review(PackageLockEvidence lockfile) {
      Map<String, Object?> check(String sdk, String? version, String? source) {
        final declaration = lockfile.sdkConstraint(sdk);
        return {
          ..._constraintCheck(sdk, declaration.constraint, version, source),
          if (declaration.status != 'recorded') 'status': declaration.status,
          if (declaration.source != null) 'source': declaration.source,
          if (declaration.constraint != null)
            'constraint': declaration.constraint,
        };
      }

      return {
        'lockfile': lockfile.report(),
        'checks': [
          check('dart', targetSdk.dart?.version, targetSdk.dart?.source),
          check('flutter', targetSdk.flutter, 'explicit_target'),
        ],
      };
    }

    return {
      'baseline': review(baseline),
      if (candidate != null) 'candidate': review(candidate),
      'sdk_origin_status': 'unverified',
    };
  }

  Map<String, Object?> _attachPackageIntervalEvidence(
    Map<String, Object?> comparison,
    List<Map<String, Object?>> intervals,
  ) {
    if (intervals.isEmpty) return comparison;
    final matched = <String, Map<String, Object?>>{};
    for (final interval in intervals) {
      final baseline = interval['baseline'] as Map;
      final target = interval['candidate'] as Map?;
      if (baseline['status'] == 'matched' && target?['status'] == 'matched') {
        final range = interval['range'] as Map<String, Object?>;
        matched[range['package'] as String] = range;
      }
    }
    for (final row in comparison['packages'] as List<Map<String, Object?>>) {
      final range = matched[row['name']];
      if (range == null ||
          row['evidence_status'] != 'interval_review_required') {
        continue;
      }
      final status = range['status'] == 'available' ? 'available' : 'partial';
      row['evidence_status'] = 'interval_evidence_$status';
      row['interval_evidence'] = {
        'status': status,
        'from': range['from'],
        'to': range['to'],
        if (range['direction'] case final String direction)
          'direction': direction,
      };
    }
    return comparison;
  }

  Map<String, Object?> _checkPackageRelease(
    String name,
    Map release,
    Object? dependencies,
    Object? overrides,
  ) {
    final version = release['version'] as String;
    final declaration = dependencies is Map ? dependencies[name] : null;
    final status = switch (declaration) {
      _ when overrides is Map && overrides.containsKey(name) =>
        'override_pending',
      String constraint => _constraintCheck(
        name,
        constraint,
        version,
        'reviewed_changelog',
      )['status'],
      _ when dependencies is Map && dependencies.containsKey(name) =>
        'source_or_constraint_unresolved',
      _ => 'no_runtime_declaration',
    };
    return {
      'version': version,
      'changelog_status': release['status'],
      'declared_constraint_status': status,
      'dependency_resolution': 'pending',
    };
  }

  Future<({int code, List<int> stdout})> _git(
    List<String> args, {
    int? maxBytes,
  }) async {
    final process = await Process.start(
      'git',
      ['--no-optional-locks', '-c', 'core.fsmonitor=false', ...args],
      workingDirectory: project.path,
      includeParentEnvironment: false,
      environment: {
        for (final entry in _gitEnvironment.entries)
          // Respect explicit user/system config selection without accepting
          // repository, index, or command overrides from the environment.
          if (!entry.key.toUpperCase().startsWith('GIT_') ||
              const {
                'GIT_CONFIG_GLOBAL',
                'GIT_CONFIG_NOSYSTEM',
                'GIT_CONFIG_SYSTEM',
              }.contains(entry.key.toUpperCase()))
            entry.key: entry.value,
        'LC_ALL': 'C',
        'GIT_ALLOW_PROTOCOL': '',
        'GIT_NO_LAZY_FETCH': '1',
        'GIT_TERMINAL_PROMPT': '0',
      },
    );
    final stdout = BytesBuilder(copy: false);
    var exceeded = false;
    void stop() => process.kill(
      Platform.isWindows ? ProcessSignal.sigterm : ProcessSignal.sigkill,
    );

    final output = process.stdout.listen((bytes) {
      if (exceeded) return;
      if (maxBytes != null && stdout.length + bytes.length > maxBytes) {
        exceeded = true;
        stop();
      } else {
        stdout.add(bytes);
      }
    });
    final errors = process.stderr.listen((_) {});
    process.stdin.close().ignore();
    try {
      await Future.wait<void>([
        output.asFuture<void>(),
        errors.asFuture<void>(),
        process.exitCode.then<void>((_) {}),
      ]).timeout(timeout);
    } on TimeoutException {
      stop();
      await Future.wait<void>([output.cancel(), errors.cancel()]);
      rethrow;
    }
    if (exceeded) {
      throw const FormatException('Git response exceeds its byte limit.');
    }
    return (code: await process.exitCode, stdout: stdout.takeBytes());
  }

  /// Observes the local Flutter cache and FVM pin without launching Flutter.
  Map<String, Object?> flutterSdkEvidence() {
    final (pin, pinUnavailable) = _projectFlutterPin();
    final dart = Platform.version.split(' ').first;
    final baseline = <String, Object?>{
      'status': 'unavailable',
      'devkit_dart_version': dart,
      if (pin != null) 'project_flutter_pin': pin,
      if (pinUnavailable) 'project_flutter_pin_status': 'unavailable',
    };
    try {
      final candidate = _flutterCache();
      if (candidate == null) {
        return {...baseline, 'evidence': 'No Flutter SDK version cache found.'};
      }
      final (cache, source) = candidate;
      final contents = _readFlutterEvidence(cache);
      if (contents == null) throw _unreadableFlutterEvidence;
      final Object? data = jsonDecode(contents);
      if (data is! Map<String, dynamic>) {
        return {
          ...baseline,
          'evidence': 'Flutter SDK version cache is invalid.',
        };
      }
      final flutter = data['frameworkVersion'] ?? data['flutterVersion'];
      final bundledDart = data['dartSdkVersion'];
      if (flutter is! String ||
          !_versionPattern.hasMatch(flutter) ||
          bundledDart is! String ||
          !_versionPattern.hasMatch(bundledDart)) {
        return {
          ...baseline,
          'evidence': 'Flutter SDK version cache is incomplete.',
        };
      }
      final revision = data['frameworkRevision'];
      if (revision is String) {
        final stamp = File(p.join(cache.parent.path, 'flutter_tools.stamp'));
        try {
          final stamped = _readFlutterEvidence(stamp)?.trim().split(':').first;
          if (stamped != null && stamped != revision) {
            return {
              ...baseline,
              'evidence': 'Flutter cache and tool snapshot stamp disagree.',
            };
          }
        } on FileSystemException {
          return {
            ...baseline,
            'evidence': 'Flutter tool snapshot stamp is unreadable.',
          };
        }
      }
      return {
        ...baseline,
        'status': 'cached',
        'source': source,
        'evidence': 'Flutter-generated bin/cache/flutter.version.json. Runtime and SDK compatibility remain unverified.',
        'flutter_version': flutter,
        'bundled_dart_version': bundledDart,
        if (pin != null && _versionPattern.hasMatch(pin))
          'matches_project_version_pin': pin == flutter,
      };
    } on FormatException {
      return {...baseline, 'evidence': 'Flutter SDK version cache is invalid.'};
    } on StackOverflowError {
      return {...baseline, 'evidence': 'Flutter SDK version cache is invalid.'};
    } on FileSystemException {
      return {
        ...baseline,
        'evidence': 'Flutter SDK version cache is unreadable.',
      };
    }
  }

  (File, String)? _flutterCache() {
    final flutterRoot = _sdkEnvironment['FLUTTER_ROOT'];
    final roots = <(String, String)>[
      if (flutterRoot != null && p.isAbsolute(flutterRoot))
        (flutterRoot, 'FLUTTER_ROOT'),
    ];
    final path =
        _sdkEnvironment['PATH'] ??
        (Platform.isWindows ? _sdkEnvironment['Path'] : null) ??
        '';
    final windows = Platform.isWindows;
    final launcher = windows ? 'flutter.bat' : 'flutter';
    for (final directory in path.split(windows ? ';' : ':')) {
      if (!p.isAbsolute(directory)) continue;
      final file = File(p.join(directory, launcher));
      if (!file.existsSync()) continue;
      try {
        final real = file.resolveSymbolicLinksSync();
        final bin = p.dirname(real);
        if (p.basename(bin) == 'bin') roots.add((p.dirname(bin), 'PATH'));
      } on FileSystemException {
        // An inaccessible launcher does not provide an SDK baseline.
      }
      break;
    }
    var unavailable = false;
    for (final (root, source) in roots) {
      final file = File(p.join(root, 'bin', 'cache', 'flutter.version.json'));
      final type = FileSystemEntity.typeSync(file.path, followLinks: false);
      if (type == FileSystemEntityType.file) {
        return (file, source);
      }
      if (type != FileSystemEntityType.notFound || !_absent(file)) {
        unavailable = true;
      }
    }
    if (unavailable) throw _unreadableFlutterEvidence;
    return null;
  }

  (String?, bool) _projectFlutterPin() {
    var unavailable = false;
    for (final (path, key) in [
      ('.fvmrc', 'flutter'),
      ('.fvm/fvm_config.json', 'flutterSdkVersion'),
    ]) {
      try {
        final contents = _readFlutterEvidence(File(project.resolve(path)));
        if (contents == null) continue;
        final Object? data = jsonDecode(contents);
        final value = data is Map<String, dynamic> ? data[key] : null;
        if (value is String &&
            (_versionPattern.hasMatch(value) ||
                const {'stable', 'beta', 'main', 'master'}.contains(value))) {
          return (value, false);
        }
      } on FileSystemException {
        // Try the next supported pin source.
      } on FormatException {
        // Try the next supported pin source.
      } on StackOverflowError {
        // Try the next supported pin source.
      }
      unavailable = true;
    }
    return (null, unavailable);
  }

  // Version metadata, tool stamps and FVM pin documents are small local inputs.
  static const _maxFlutterEvidenceBytes = 64 * 1024;
  static const _unreadableFlutterEvidence = FileSystemException(
    'Could not read Flutter SDK evidence.',
  );

  static String? _readFlutterEvidence(File file) {
    final type = FileSystemEntity.typeSync(file.path, followLinks: false);
    if (type == FileSystemEntityType.notFound && _absent(file)) return null;
    if (type != FileSystemEntityType.file) throw _unreadableFlutterEvidence;
    final before = file.statSync();
    if (before.type != FileSystemEntityType.file ||
        (!Platform.isWindows && (before.mode & 0xf000) != 0x8000) ||
        before.size > _maxFlutterEvidenceBytes) {
      throw _unreadableFlutterEvidence;
    }
    final input = file.openSync();
    try {
      final bytes = input.readSync(before.size);
      if (bytes.length != before.size ||
          input.readByteSync() != -1 ||
          input.lengthSync() != before.size ||
          FileSystemEntity.typeSync(file.path, followLinks: false) !=
              FileSystemEntityType.file) {
        throw _unreadableFlutterEvidence;
      }
      final after = file.statSync();
      if (after.type != before.type ||
          after.size != before.size ||
          after.mode != before.mode ||
          after.changed != before.changed ||
          after.modified != before.modified) {
        throw _unreadableFlutterEvidence;
      }
      return utf8.decode(bytes);
    } on FormatException {
      throw _unreadableFlutterEvidence;
    } finally {
      input.closeSync();
    }
  }

  // The native no-follow leaf lookup distinguishes absent paths from failures
  // that typeSync also reports as notFound.
  static bool _absent(File file) {
    try {
      Link(file.path).targetSync();
      return false;
    } on FileSystemException catch (error) {
      final code = error.osError?.errorCode;
      return code == 2 || (Platform.isWindows && code == 3);
    }
  }

  List<Map<String, Object?>> _platforms() {
    final supportedHost = {
      'android': Platform.isLinux || Platform.isMacOS || Platform.isWindows,
      'ios': Platform.isMacOS,
      'linux': Platform.isLinux,
      'macos': Platform.isMacOS,
      'web': Platform.isLinux || Platform.isMacOS || Platform.isWindows,
      'windows': Platform.isWindows,
    };
    const checks = {
      'android': [
        'Gradle',
        'Android Gradle Plugin',
        'Java',
        'Kotlin',
        'Android SDK',
      ],
      'ios': [
        'Xcode',
        'iOS deployment target',
        'Swift',
        'native dependencies',
        'signing',
      ],
      'linux': ['CMake', 'C++ compiler', 'native libraries'],
      'macos': [
        'Xcode',
        'macOS deployment target',
        'native dependencies',
        'entitlements',
      ],
      'web': [
        'bootstrap',
        'JavaScript interoperability',
        'web build configuration',
      ],
      'windows': ['CMake', 'MSVC', 'Windows SDK', 'native libraries'],
    };
    final result = <Map<String, Object?>>[];
    for (final entry in supportedHost.entries) {
      final type = FileSystemEntity.typeSync(
        p.join(project.path, entry.key),
        followLinks: false,
      );
      if (type != FileSystemEntityType.directory &&
          type != FileSystemEntityType.link) {
        continue;
      }
      result.add({
        'platform': entry.key,
        'status': type == FileSystemEntityType.link
            ? 'path_unverified'
            : entry.value
            ? 'toolchain_unverified'
            : 'host_unsupported',
        'checks': checks[entry.key],
      });
    }
    return result;
  }
}

final _versionPattern = RegExp(
  r'^[0-9]+\.[0-9]+\.[0-9]+(?:-[0-9A-Za-z][0-9A-Za-z.-]{0,63})?(?:\+[0-9A-Za-z.-]{1,64})?$',
);

Map<String, Object?> _unavailable(String evidence, {int? exitCode}) => {
  'status': 'unavailable',
  'evidence': evidence,
  if (exitCode != null) 'git_exit_code': exitCode,
};

Map<String, String> _step(String id, String kind, String description) => {
  'id': id,
  'kind': kind,
  'description': description,
  'status': 'pending',
};

String _singleLine(List<int> bytes) {
  final value = utf8.decode(bytes);
  if (!value.endsWith('\n')) {
    throw const FormatException('Expected a newline-terminated Git response.');
  }
  final terminator = Platform.isWindows && value.endsWith('\r\n') ? 2 : 1;
  return value.substring(0, value.length - terminator);
}

List<List<int>> _nulRecords(List<int> bytes) {
  if (bytes.isEmpty) return [];
  if (bytes.last != 0) {
    throw const FormatException('Expected NUL-terminated Git entries.');
  }
  final records = <List<int>>[];
  var start = 0;
  for (var i = 0; i < bytes.length; i++) {
    if (bytes[i] != 0) continue;
    records.add(bytes.sublist(start, i));
    start = i + 1;
  }
  return records;
}

List<Map<String, Object?>> _parseNameStatus(List<int> bytes) {
  final records = _nulRecords(bytes);
  final changes = <Map<String, Object?>>[];
  final statusPattern = RegExp(r'^(?:[AMDT]|[RC][0-9]{1,3})$');
  for (var i = 0; i < records.length;) {
    final status = ascii.decode(records[i++]);
    if (!statusPattern.hasMatch(status)) {
      throw const FormatException('Unsupported Git comparison change status.');
    }
    final moved = status.startsWith('R') || status.startsWith('C');
    if (i + (moved ? 1 : 0) >= records.length) {
      throw const FormatException('Git comparison omitted a changed path.');
    }
    final first = records[i++];
    final destination = moved ? records[i++] : first;
    if (first.isEmpty || destination.isEmpty) {
      throw const FormatException('Git comparison returned an empty path.');
    }
    changes.add({
      ..._pathFields('path', destination),
      'index_status': status[0],
      'worktree_status': ' ',
      if (moved) ..._pathFields('original_path', first),
    });
  }
  return changes;
}

(String?, Map<String, Object?>?, List<Map<String, Object?>>) _parseStatus(
  List<int> bytes,
) {
  final records = _nulRecords(bytes);
  if (records.isEmpty) {
    throw const FormatException('Git status omitted the branch header.');
  }
  final header = utf8.decode(records.first, allowMalformed: true);
  if (!header.startsWith('## ')) {
    throw const FormatException('Git status omitted the branch header.');
  }
  final head = header.substring(3);
  const unborn = 'No commits yet on ';
  final separator = head.indexOf('...');
  final branch = head == 'HEAD (no branch)'
      ? null
      : head.startsWith(unborn)
      ? head.substring(unborn.length)
      : separator == -1
      ? head
      : head.substring(0, separator);
  final upstream = separator == -1
      ? null
      : _parseUpstream(head.substring(separator + 3));
  final changes = <Map<String, Object?>>[];
  for (var i = 1; i < records.length; i++) {
    final record = records[i];
    if (record.length < 4 || record[2] != 32) {
      throw const FormatException('Malformed Git status entry.');
    }
    final status = ascii.decode(record.take(2).toList());
    if (status != '??' && !RegExp(r'^[ MADRCTU]{2}$').hasMatch(status)) {
      throw const FormatException('Unrecognized Git status code.');
    }
    final index = status[0];
    final worktree = status[1];
    final untracked = status == '??';
    final conflict = const {
      'DD',
      'AU',
      'UD',
      'UA',
      'DU',
      'AA',
      'UU',
    }.contains(status);
    final move = status.contains('R') || status.contains('C');
    if (move && (i + 1 == records.length || records[i + 1].isEmpty)) {
      throw const FormatException('Git status omitted a rename source.');
    }
    changes.add({
      ..._pathFields('path', record.sublist(3)),
      'index_status': index,
      'worktree_status': worktree,
      'staged': !untracked && !conflict && index != ' ',
      'unstaged': !untracked && !conflict && worktree != ' ',
      'untracked': untracked,
      'conflicted': conflict,
      if (move) ..._pathFields('original_path', records[++i]),
    });
  }
  return (branch, upstream, changes);
}

Map<String, Object?> _parseUpstream(String tracking) {
  final split = tracking.indexOf(' ');
  if (split == -1) {
    return {'name': tracking, 'status': 'available', 'ahead': 0, 'behind': 0};
  }
  final name = tracking.substring(0, split);
  final details = tracking.substring(split + 1);
  if (details == '[gone]') return {'name': name, 'status': 'gone'};
  final counts = RegExp(
    r'^\[(?:ahead (\d+)(?:, behind (\d+))?|behind (\d+))\]$',
  ).firstMatch(details);
  if (counts == null) {
    throw const FormatException('Unrecognized Git upstream status.');
  }
  return {
    'name': name,
    'status': 'available',
    'ahead': int.parse(counts[1] ?? '0'),
    'behind': int.parse(counts[2] ?? counts[3] ?? '0'),
  };
}

Map<String, String> _pathFields(String field, List<int> bytes) {
  try {
    return {field: utf8.decode(bytes)};
  } on FormatException {
    return {
      field: utf8.decode(bytes, allowMalformed: true),
      '${field}_bytes_base64': base64Encode(bytes),
    };
  }
}
