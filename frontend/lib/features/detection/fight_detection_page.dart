import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../core/theme.dart';
import 'detection_repository.dart';

class FightDetectionPage extends ConsumerStatefulWidget {
  const FightDetectionPage({super.key});

  @override
  ConsumerState<FightDetectionPage> createState() => _FightDetectionPageState();
}

class _FightDetectionPageState extends ConsumerState<FightDetectionPage> {
  PlatformFile? _file;
  bool _loading = false;
  String? _error;
  Map<String, dynamic>? _result;

  Future<void> _pickFile() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'bmp', 'mp4', 'avi', 'mov', 'mkv', 'webm'],
      withData: true,
    );
    if (picked == null || picked.files.isEmpty) return;
    setState(() {
      _file = picked.files.single;
      _error = null;
      _result = null;
    });
  }

  Future<void> _runDetection() async {
    final file = _file;
    if (file == null) {
      setState(() => _error = 'Please select an image or video first.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _result = null;
    });
    try {
      final res = await ref.read(detectionRepositoryProvider).detectFight(file);
      setState(() => _result = res);
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    final fightDetected = result?['fight_detected'] == true;

    return Scaffold(
      appBar: AppBar(title: const Text('Fight Detection Test')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Card(
                  color: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'YOLO Fight / Violence Detection',
                          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.textDark),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Upload an image or video to test your model. '
                          'Place your downloaded model at backend/models/fight.pt '
                          '(or set FIGHT_MODEL_PATH in backend/.env), then run detection.',
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            OutlinedButton.icon(
                              onPressed: _loading ? null : _pickFile,
                              icon: const Icon(Icons.upload_file),
                              label: const Text('Select image/video'),
                            ),
                            FilledButton.icon(
                              onPressed: _loading ? null : _runDetection,
                              icon: _loading
                                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                  : const Icon(Icons.play_arrow_rounded),
                              label: Text(_loading ? 'Running...' : 'Run detection'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _file == null ? 'No file selected.' : 'Selected: ${_file!.name}',
                          style: const TextStyle(color: Colors.black87),
                        ),
                      ],
                    ),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  Card(
                    color: Colors.red.shade50,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(_error!, style: TextStyle(color: Colors.red.shade800)),
                    ),
                  ),
                ],
                if (result != null) ...[
                  const SizedBox(height: 16),
                  Card(
                    color: fightDetected ? Colors.red.shade50 : Colors.green.shade50,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                fightDetected ? Icons.warning_amber_rounded : Icons.verified_outlined,
                                color: fightDetected ? Colors.red.shade700 : Colors.green.shade700,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                fightDetected ? 'Fight / violence detected' : 'No fight detected',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: fightDetected ? Colors.red.shade800 : Colors.green.shade800,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          _kv('Model', result['model_path']?.toString() ?? '-'),
                          _kv('Media type', result['media_type']?.toString() ?? '-'),
                          _kv('Frames analyzed', result['frames_analyzed']?.toString() ?? '-'),
                          _kv('Max confidence', result['max_confidence']?.toString() ?? '-'),
                          _kv('Labels', (result['labels'] as List?)?.join(', ') ?? '-'),
                          _kv('Total detections', '${result['total_detections'] ?? (result['detections'] as List?)?.length ?? 0}'),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Card(
                    color: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Detections (top results)', style: TextStyle(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 8),
                          if (((result['detections'] as List?) ?? []).isEmpty)
                            const Text('No detections returned.')
                          else
                            ...((result['detections'] as List).take(20).map((d) {
                              final m = Map<String, dynamic>.from(d as Map);
                              return ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                leading: const Icon(Icons.crop_square, color: AppColors.primary),
                                title: Text('${m['label'] ?? 'object'}  (${m['confidence'] ?? '-'})'),
                                subtitle: Text('frame: ${m['frame_index'] ?? '-'}  bbox: ${m['bbox_xyxy'] ?? '-'}'),
                              );
                            })),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _kv(String k, String v) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: RichText(
        text: TextSpan(
          style: const TextStyle(color: Colors.black87, height: 1.4),
          children: [
            TextSpan(text: '$k: ', style: const TextStyle(fontWeight: FontWeight.w700)),
            TextSpan(text: v),
          ],
        ),
      ),
    );
  }
}
