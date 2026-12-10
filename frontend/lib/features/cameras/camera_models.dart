class CameraItem {
  CameraItem({
    required this.id,
    required this.name,
    required this.code,
    required this.locationName,
    required this.description,
    required this.streamUrl,
    required this.streamType,
    required this.status,
    required this.isActive,
    required this.lastHeartbeatAt,
    required this.createdByUsername,
    required this.createdAt,
    required this.updatedAt,
  });

  final int id;
  final String name;
  final String code;
  final String locationName;
  final String description;
  final String? streamUrl; // hidden for non-admins by backend
  final String streamType;
  final String status;
  final bool isActive;
  final String? lastHeartbeatAt;
  final String? createdByUsername;
  final String? createdAt;
  final String? updatedAt;

  factory CameraItem.fromJson(Map<String, dynamic> j) {
    return CameraItem(
      id: j['id'] as int,
      name: (j['name'] ?? '') as String,
      code: (j['code'] ?? '') as String,
      locationName: (j['location_name'] ?? '') as String,
      description: (j['description'] ?? '') as String,
      streamUrl: j['stream_url'] as String?,
      streamType: (j['stream_type'] ?? 'RTSP') as String,
      status: (j['status'] ?? 'INACTIVE') as String,
      isActive: (j['is_active'] ?? true) as bool,
      lastHeartbeatAt: j['last_heartbeat_at'] as String?,
      createdByUsername: j['created_by_username'] as String?,
      createdAt: j['created_at'] as String?,
      updatedAt: j['updated_at'] as String?,
    );
  }
}
