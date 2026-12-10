import '../../core/config.dart';

class IncidentItem {
  IncidentItem({
    required this.id,
    required this.camera,
    required this.cameraCode,
    required this.cameraName,
    required this.cameraLocation,
    required this.type,
    required this.severity,
    required this.status,
    required this.description,
    required this.occurredAt,
    required this.confidence,
    required this.snapshotUrl,
    required this.clipUrl,
    required this.acknowledgedByUsername,
    required this.acknowledgedAt,
    required this.resolvedByUsername,
    required this.resolvedAt,
    required this.resolutionNote,
    required this.createdAt,
  });

  final int id;
  final int camera;
  final String cameraCode;
  final String cameraName;
  final String cameraLocation;
  final String type;
  final String severity;
  final String status;
  final String description;
  final String? occurredAt;
  final double? confidence;
  final String? snapshotUrl;
  final String? clipUrl;
  final String? acknowledgedByUsername;
  final String? acknowledgedAt;
  final String? resolvedByUsername;
  final String? resolvedAt;
  final String resolutionNote;
  final String? createdAt;

  static String? _absUrl(dynamic value) {
    if (value == null) return null;
    final raw = value.toString();
    if (raw.isEmpty) return null;
    if (raw.startsWith('http://') || raw.startsWith('https://')) return raw;
    if (raw.startsWith('/')) return '${AppConfig.apiBase}$raw';
    return raw;
  }

  factory IncidentItem.fromJson(Map<String, dynamic> j) {
    return IncidentItem(
      id: j['id'] as int,
      camera: j['camera'] as int,
      cameraCode: (j['camera_code'] ?? '') as String,
      cameraName: (j['camera_name'] ?? '') as String,
      cameraLocation: (j['camera_location'] ?? '') as String,
      type: (j['type'] ?? '') as String,
      severity: (j['severity'] ?? '') as String,
      status: (j['status'] ?? '') as String,
      description: (j['description'] ?? '') as String,
      occurredAt: j['occurred_at'] as String?,
      confidence: (j['confidence'] as num?)?.toDouble(),
      snapshotUrl: _absUrl(j['snapshot']),
      clipUrl: _absUrl(j['clip']),
      acknowledgedByUsername: j['acknowledged_by_username'] as String?,
      acknowledgedAt: j['acknowledged_at'] as String?,
      resolvedByUsername: j['resolved_by_username'] as String?,
      resolvedAt: j['resolved_at'] as String?,
      resolutionNote: (j['resolution_note'] ?? '') as String,
      createdAt: j['created_at'] as String?,
    );
  }
}
