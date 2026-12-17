import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../core/theme.dart';
import '../cameras/camera_models.dart';
import '../cameras/cameras_repository.dart';

class LiveMonitoringPage extends ConsumerStatefulWidget {
  const LiveMonitoringPage({super.key});

  @override
  ConsumerState<LiveMonitoringPage> createState() => _LiveMonitoringPageState();
}

class _LiveMonitoringPageState extends ConsumerState<LiveMonitoringPage> {
  late Future<_MonitoringData> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_MonitoringData> _load() async {
    final repo = ref.read(camerasRepositoryProvider);
    final results = await Future.wait([repo.summary(), repo.list()]);
    return _MonitoringData(
      summary: Map<String, dynamic>.from(results[0] as Map),
      cameras: (results[1] as List).cast<CameraItem>(),
    );
  }

  void _refresh() => setState(() => _future = _load());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Live Monitoring'),
        actions: [IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh))],
      ),
      body: FutureBuilder<_MonitoringData>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            final err = snapshot.error;
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(err is ApiException ? err.message : err.toString(), textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    OutlinedButton(onPressed: _refresh, child: const Text('Retry')),
                  ],
                ),
              ),
            );
          }

          final data = snapshot.data!;
          final byStatus = Map<String, dynamic>.from((data.summary['by_status'] as Map?) ?? {});
          final cameras = data.cameras;

          return RefreshIndicator(
            onRefresh: () async => _refresh(),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _StatCard(label: 'Total cameras', value: '${data.summary['total'] ?? 0}', color: AppColors.primary),
                    _StatCard(label: 'Active', value: '${byStatus['ACTIVE'] ?? 0}', color: Colors.green.shade700),
                    _StatCard(label: 'Offline', value: '${byStatus['OFFLINE'] ?? 0}', color: Colors.orange.shade700),
                    _StatCard(label: 'Error', value: '${byStatus['ERROR'] ?? 0}', color: Colors.red.shade700),
                    _StatCard(label: 'Inactive', value: '${byStatus['INACTIVE'] ?? 0}', color: Colors.grey.shade700),
                  ],
                ),
                const SizedBox(height: 20),
                Text('Camera feeds', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800, color: AppColors.textDark)),
                const SizedBox(height: 8),
                const Text('Select a camera to view details/preview. RTSP feeds need a gateway/player; HTTP/MJPEG URLs can preview directly.'),
                const SizedBox(height: 16),
                if (cameras.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('No cameras configured yet. Add cameras from the Cameras screen.'),
                    ),
                  )
                else
                  LayoutBuilder(builder: (context, constraints) {
                    final wide = constraints.maxWidth > 900;
                    return GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: cameras.length,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: wide ? 3 : (constraints.maxWidth > 600 ? 2 : 1),
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        childAspectRatio: wide ? 1.15 : 1.1,
                      ),
                      itemBuilder: (context, i) => _CameraMonitorCard(
                        camera: cameras[i],
                        onTap: () => _openCameraDetail(context, cameras[i]),
                      ),
                    );
                  }),
              ],
            ),
          );
        },
      ),
    );
  }

  void _openCameraDetail(BuildContext context, CameraItem camera) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.8,
        minChildSize: 0.4,
        maxChildSize: 0.95,
        builder: (context, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.all(16),
          children: [
            Text('${camera.code} — ${camera.name}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(camera.locationName, style: const TextStyle(color: Colors.black54)),
            const SizedBox(height: 16),
            _Preview(camera: camera),
            const SizedBox(height: 16),
            _DetailRow(label: 'Status', value: camera.status),
            _DetailRow(label: 'Enabled', value: camera.isActive ? 'Yes' : 'No'),
            _DetailRow(label: 'Stream type', value: camera.streamType),
            _DetailRow(label: 'Last heartbeat', value: camera.lastHeartbeatAt ?? 'No heartbeat yet'),
            _DetailRow(label: 'Stream URL', value: camera.streamUrl ?? 'Hidden (admin only)'),
            _DetailRow(label: 'Description', value: camera.description.isEmpty ? '-' : camera.description),
          ],
        ),
      ),
    );
  }
}

class _MonitoringData {
  _MonitoringData({required this.summary, required this.cameras});
  final Map<String, dynamic> summary;
  final List<CameraItem> cameras;
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value, required this.color});
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 170,
      child: Card(
        color: Colors.white,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(value, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: color)),
            const SizedBox(height: 4),
            Text(label),
          ]),
        ),
      ),
    );
  }
}

class _CameraMonitorCard extends StatelessWidget {
  const _CameraMonitorCard({required this.camera, required this.onTap});
  final CameraItem camera;
  final VoidCallback onTap;

  Color get _statusColor {
    switch (camera.status) {
      case 'ACTIVE':
        return Colors.green;
      case 'OFFLINE':
        return Colors.orange;
      case 'ERROR':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(Icons.videocam_outlined, color: _statusColor),
              const SizedBox(width: 8),
              Expanded(child: Text(camera.code, style: const TextStyle(fontWeight: FontWeight.w800))),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(color: _statusColor.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(999)),
                child: Text(camera.status, style: TextStyle(color: _statusColor, fontWeight: FontWeight.w700, fontSize: 12)),
              ),
            ]),
            const SizedBox(height: 10),
            Text(camera.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text(camera.locationName, style: const TextStyle(color: Colors.black54)),
            const Spacer(),
            Text('Type: ${camera.streamType}', style: const TextStyle(color: Colors.black87)),
            const SizedBox(height: 4),
            Text(camera.isActive ? 'Enabled' : 'Disabled', style: TextStyle(color: camera.isActive ? Colors.green.shade700 : Colors.grey.shade700)),
          ]),
        ),
      ),
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview({required this.camera});
  final CameraItem camera;

  @override
  Widget build(BuildContext context) {
    final url = camera.streamUrl;
    final canPreview = url != null && (url.startsWith('http://') || url.startsWith('https://'));

    return Container(
      height: 260,
      decoration: BoxDecoration(color: Colors.black12, borderRadius: BorderRadius.circular(12)),
      clipBehavior: Clip.antiAlias,
      child: canPreview
          ? Image.network(
              url,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stack) => _PreviewFallback(camera: camera, message: 'Preview unavailable for this URL.'),
              loadingBuilder: (context, child, progress) {
                if (progress == null) return child;
                return const Center(child: CircularProgressIndicator());
              },
            )
          : _PreviewFallback(
              camera: camera,
              message: url == null
                  ? 'Stream URL is hidden for your role or not available.'
                  : 'RTSP/FILE/Webcam preview is not embedded in Flutter MVP. Use a backend stream gateway or external player.',
            ),
    );
  }
}

class _PreviewFallback extends StatelessWidget {
  const _PreviewFallback({required this.camera, required this.message});
  final CameraItem camera;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.videocam_off_outlined, size: 42, color: Colors.black45),
            const SizedBox(height: 10),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text('Camera: ${camera.code} (${camera.streamType})', style: const TextStyle(color: Colors.black54)),
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 120, child: Text('$label:', style: const TextStyle(fontWeight: FontWeight.w700))),
        Expanded(child: Text(value)),
      ]),
    );
  }
}
