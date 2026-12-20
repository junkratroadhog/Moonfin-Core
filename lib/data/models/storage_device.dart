// Models for the Storage Manager (ported from the TV app's Storage view + scraper /picker/api/storages).
// The scraper is the single source of truth: it owns storages.json (encrypted secrets, never sent here)
// and merges the mounter sidecar's live mount-status.json into GET /storages. These models only parse
// what the server already decided — they never hold secrets and never compute desired state locally.

/// One attached storage device (or the app's own `local-main` volume).
class StorageDevice {
  final String id;
  final String name;
  final String type; // s3|b2|drive|onedrive|dropbox|sftp|webdav|smb|local
  final String role; // archive|library|download  ('' for local-main, which uses [roles])
  final List<String> roles; // local-main: [downloads,movies,tv]; attached: [role]
  final String path;
  final Map<String, dynamic> options; // non-secret params; set secrets arrive masked as '••••'

  // Capacity (bytes). Null until a successful test/mount reports it.
  final int? total;
  final int? used;
  final int? free;

  final bool writable;
  final bool isDefault; // local-main
  final String? owner; // null for local-main (app infra)
  final String? ownerName;
  final String status; // configured|reachable|error|mounted
  final Map<String, dynamic>? lastTest;
  final int? createdAt;

  // Mount: `mountDesired` is what we asked for; `mounted` is the sidecar's ACTUAL state (merged in GET).
  final bool mountDesired;
  final bool mounted;
  final String? mountPath;
  final String? mountError;

  // Role state.
  final bool library;
  final String? libraryName;
  final String? libraryKind; // movies|tv
  final bool downloadTarget;
  final int archiveDays;
  final bool archiveArmed; // a sweep is queued/was requested
  final int? archiveLastSweep;
  final int archiveMovedCount;

  const StorageDevice({
    required this.id,
    required this.name,
    required this.type,
    required this.role,
    required this.roles,
    required this.path,
    required this.options,
    this.total,
    this.used,
    this.free,
    this.writable = true,
    this.isDefault = false,
    this.owner,
    this.ownerName,
    this.status = 'configured',
    this.lastTest,
    this.createdAt,
    this.mountDesired = false,
    this.mounted = false,
    this.mountPath,
    this.mountError,
    this.library = false,
    this.libraryName,
    this.libraryKind,
    this.downloadTarget = false,
    this.archiveDays = 0,
    this.archiveArmed = false,
    this.archiveLastSweep,
    this.archiveMovedCount = 0,
  });

  bool get isLocalMain => id == 'local-main' || isDefault;
  bool get isEditable => !isLocalMain;

  /// 0..100, or null when capacity is unknown (keep the bar in an "unknown" state rather than faking 0).
  int? get usedPercent {
    final t = total, u = used;
    if (t == null || t <= 0 || u == null) return null;
    final p = (u / t * 100).round();
    return p < 0 ? 0 : (p > 100 ? 100 : p);
  }

  /// Mount lifecycle for the status pill — mirrors the TV app exactly.
  /// mounted → mounting (desired but not yet actual) → error → idle.
  String get mountState {
    if (mounted) return 'mounted';
    if (mountError != null && mountError!.isNotEmpty) return 'error';
    if (mountDesired) return 'mounting';
    return 'idle';
  }

  factory StorageDevice.fromJson(Map<String, dynamic> j) {
    List<String> asStrList(dynamic v) =>
        (v as List<dynamic>?)?.map((e) => e.toString()).toList() ?? const [];
    final role = j['role'] as String? ?? '';
    return StorageDevice(
      id: (j['id'] ?? '').toString(),
      name: j['name'] as String? ?? '',
      type: j['type'] as String? ?? '',
      role: role,
      roles: j['roles'] != null ? asStrList(j['roles']) : (role.isNotEmpty ? [role] : const []),
      path: j['path'] as String? ?? '',
      options: (j['options'] as Map?)?.cast<String, dynamic>() ?? const {},
      total: (j['total'] as num?)?.toInt(),
      used: (j['used'] as num?)?.toInt(),
      free: (j['free'] as num?)?.toInt(),
      writable: j['writable'] as bool? ?? true,
      isDefault: j['isDefault'] as bool? ?? false,
      owner: j['owner'] as String?,
      ownerName: j['ownerName'] as String?,
      status: j['status'] as String? ?? 'configured',
      lastTest: (j['lastTest'] as Map?)?.cast<String, dynamic>(),
      createdAt: (j['createdAt'] as num?)?.toInt(),
      mountDesired: j['mount'] as bool? ?? false,
      mounted: j['mounted'] as bool? ?? false,
      mountPath: j['mountPath'] as String?,
      mountError: j['mountError'] as String?,
      library: j['library'] as bool? ?? false,
      libraryName: j['libraryName'] as String?,
      libraryKind: j['libraryKind'] as String?,
      downloadTarget: j['downloadTarget'] as bool? ?? false,
      archiveDays: (j['archiveDays'] as num?)?.toInt() ?? 0,
      archiveArmed: j['archiveRun'] as bool? ?? false,
      archiveLastSweep: (j['archiveLastSweep'] as num?)?.toInt(),
      archiveMovedCount: (j['archiveMovedCount'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Summed capacity across all visible devices (bytes).
class StorageAggregate {
  final int total;
  final int used;
  final int free;
  const StorageAggregate({this.total = 0, this.used = 0, this.free = 0});

  factory StorageAggregate.fromJson(Map<String, dynamic> j) => StorageAggregate(
        total: (j['total'] as num?)?.toInt() ?? 0,
        used: (j['used'] as num?)?.toInt() ?? 0,
        free: (j['free'] as num?)?.toInt() ?? 0,
      );

  int? get usedPercent {
    if (total <= 0) return null;
    final p = (used / total * 100).round();
    return p < 0 ? 0 : (p > 100 ? 100 : p);
  }
}

/// Who is viewing — drives admin-only gating (library/archive) client-side (server re-enforces).
class StorageViewer {
  final String role; // admin|subscriber|anon
  final String? userId;
  const StorageViewer({this.role = 'anon', this.userId});
  bool get isAdmin => role == 'admin';

  factory StorageViewer.fromJson(Map<String, dynamic> j) => StorageViewer(
        role: j['role'] as String? ?? 'anon',
        userId: j['userId'] as String?,
      );
}

/// Full GET /storages payload.
class StorageList {
  final List<StorageDevice> devices;
  final StorageAggregate aggregate;
  final StorageViewer viewer;
  final List<String> types;
  final List<String> roles;

  const StorageList({
    this.devices = const [],
    this.aggregate = const StorageAggregate(),
    this.viewer = const StorageViewer(),
    this.types = const [],
    this.roles = const [],
  });

  factory StorageList.fromJson(Map<String, dynamic> j) => StorageList(
        devices: (j['storages'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(StorageDevice.fromJson)
            .toList(),
        aggregate: j['aggregate'] is Map<String, dynamic>
            ? StorageAggregate.fromJson(j['aggregate'] as Map<String, dynamic>)
            : const StorageAggregate(),
        viewer: j['viewer'] is Map<String, dynamic>
            ? StorageViewer.fromJson(j['viewer'] as Map<String, dynamic>)
            : const StorageViewer(),
        types: (j['types'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? const [],
        roles: (j['roles'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? const [],
      );
}

/// One input field for a storage type's add form (from GET /storages/schema).
class StorageField {
  final String key;
  final bool secret;
  final bool required;
  final String hint;
  const StorageField({
    required this.key,
    this.secret = false,
    this.required = false,
    this.hint = '',
  });

  factory StorageField.fromJson(Map<String, dynamic> j) => StorageField(
        key: j['key'] as String? ?? '',
        secret: j['secret'] as bool? ?? false,
        required: j['required'] as bool? ?? false,
        hint: j['hint'] as String? ?? '',
      );
}

/// The add-form spec for one storage type.
class StorageTypeSpec {
  final List<StorageField> fields;
  final String pathExample; // placeholder, e.g. 'bucket/subpath'
  final bool pathRequired;
  const StorageTypeSpec({
    this.fields = const [],
    this.pathExample = '',
    this.pathRequired = false,
  });

  factory StorageTypeSpec.fromJson(Map<String, dynamic> j) => StorageTypeSpec(
        fields: (j['fields'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(StorageField.fromJson)
            .toList(),
        pathExample: j['path'] as String? ?? '',
        pathRequired: j['pathRequired'] as bool? ?? false,
      );
}

/// GET /storages/schema — data-driven add form (new server types need no client change).
class StorageSchema {
  final Map<String, StorageTypeSpec> types;
  final List<String> roles;
  const StorageSchema({this.types = const {}, this.roles = const []});

  factory StorageSchema.fromJson(Map<String, dynamic> j) {
    final raw = (j['schema'] as Map?)?.cast<String, dynamic>() ?? const {};
    final types = <String, StorageTypeSpec>{};
    raw.forEach((k, v) {
      if (v is Map<String, dynamic>) types[k] = StorageTypeSpec.fromJson(v);
    });
    return StorageSchema(
      types: types,
      roles: (j['roles'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? const [],
    );
  }
}
