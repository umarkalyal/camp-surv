import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../core/theme.dart';
import 'detection_repository.dart';

class PersonDetectionPage extends ConsumerStatefulWidget {
  const PersonDetectionPage({super.key});

  @override
  ConsumerState<PersonDetectionPage> createState() => _PersonDetectionPageState();
}

class _PersonDetectionPageState extends ConsumerState<PersonDetectionPage> {
  PlatformFile? _file;
  bool _loading = false;
  String? _error;
  Map<String, dynamic>? _result;
  double _conf = 0.40;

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
      final res = await ref.read(detectionRepositoryProvider).detectPerson(file, conf: _conf);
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
    final personDetected = result?['person_detected'] == true;
    final detections = ((result?['detections'] as List?) ?? []).cast<dynamic>();

    return Scaffold(
      appBar: AppBar(title: const Text('Person Detection Test')),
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
                          'YOLOv8 Person Detection (Pretrained)',
                          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.textDark),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Upload an image or video to test person detection. '
                          'Uses pretrained YOLOv8n (COCO class: person). '
                          'Model path: backend/models/yolov8n.pt (or PERSON_MODEL_PATH in backend/.env).',
                        ),
                        const SizedBox(height: 16),
                        Text('Confidence threshold: ${_conf.toStringAsFixed(2)}'),
                        Slider(
                          value: _conf,
                          min: 0.10,
                          max: 0.95,
                          divisions: 17,
                          label: _conf.toStringAsFixed(2),
                          onChanged: _loading ? null : (v) => setState(() => _conf = v),
                        ),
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
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                    )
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
                    color: personDetected ? Colors.blue.shade50 : Colors.orange.shade50,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                personDetected ? Icons.people_alt_outlined : Icons.person_off_outlined,
                                color: personDetected ? Colors.blue.shade700 : Colors.orange.shade700,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                personDetected ? 'Person(s) detected' : 'No person detected',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: personDetected ? Colors.blue.shade800 : Colors.orange.shade800,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          _kv('Model', result['model_path']?.toString() ?? '-'),
                          _kv('Media type', result['media_type']?.toString() ?? '-'),
                          _kv('Frames analyzed', result['frames_analyzed']?.toString() ?? '-'),
                          _kv('Person count (max/frame)', result['person_count']?.toString() ?? '-'),
                          _kv('Max confidence', result['max_confidence']?.toString() ?? '-'),
                          _kv('Total detections', '${result['total_detections'] ?? detections.length}'),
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
                          if (detections.isEmpty)
                            const Text('No detections returned.')
                          else
                            ...detections.take(30).map((d) {
                              final m = Map<String, dynamic>.from(d as Map);
                              return ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                leading: const Icon(Icons.person_pin_circle_outlined, color: AppColors.primary),
                                title: Text('person  (${m['confidence'] ?? '-'})'),
                                subtitle: Text(
                                  'frame: ${m['frame_index'] ?? '-'}  '
                                  'track: ${m['track_id'] ?? '-'}  '
                                  'bbox: ${m['bbox_xyxy'] ?? '-'}',
                                ),
                              );
                            }),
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
