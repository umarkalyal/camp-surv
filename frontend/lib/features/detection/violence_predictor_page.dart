import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../core/theme.dart';
import 'detection_repository.dart';

class ViolencePredictorPage extends ConsumerStatefulWidget {
  const ViolencePredictorPage({super.key});

  @override
  ConsumerState<ViolencePredictorPage> createState() => _ViolencePredictorPageState();
}

class _ViolencePredictorPageState extends ConsumerState<ViolencePredictorPage> {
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

  Future<void> _runPrediction() async {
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
      final res = await ref.read(detectionRepositoryProvider).classifyViolence(file);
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
    final isViolent = result?['is_violent'] == true;
    final frameScores = ((result?['frame_scores'] as List?) ?? []).cast<dynamic>();

    return Scaffold(
      appBar: AppBar(title: const Text('Violence Classification')),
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
                          'Violence Classification (YOLOv8)',
                          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.textDark),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Upload an image or video to classify it using the trained violence classification model. '
                          'The model returns a violence score and a final label based on the configured threshold.',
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
                              onPressed: _loading ? null : _runPrediction,
                              icon: _loading
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                    )
                                  : const Icon(Icons.play_arrow_rounded),
                              label: Text(_loading ? 'Running...' : 'Run prediction'),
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
                    color: isViolent ? Colors.red.shade50 : Colors.green.shade50,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                isViolent ? Icons.warning_amber_rounded : Icons.verified_outlined,
                                color: isViolent ? Colors.red.shade700 : Colors.green.shade700,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                isViolent ? 'Violence detected' : 'No violence detected',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: isViolent ? Colors.red.shade800 : Colors.green.shade800,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          _kv('Label', result['label']?.toString() ?? '-'),
                          _kv('Violence score', result['violence_score']?.toString() ?? '-'),
                          _kv('Threshold', result['threshold']?.toString() ?? '-'),
                          _kv('Media type', result['media_type']?.toString() ?? '-'),
                          _kv('Frames analyzed', result['frames_analyzed']?.toString() ?? '-'),
                          _kv('Model', result['model_path']?.toString() ?? '-'),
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
                          const Text('Frame scores', style: TextStyle(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 8),
                          if (frameScores.isEmpty)
                            const Text('No frame scores returned.')
                          else
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: frameScores.asMap().entries.map((entry) {
                                final score = (entry.value as num?)?.toDouble() ?? 0.0;
                                final violentFrame = score >= ((result['threshold'] as num?)?.toDouble() ?? 0.32);
                                return Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: violentFrame ? Colors.red.shade50 : Colors.green.shade50,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: violentFrame ? Colors.red.shade200 : Colors.green.shade200,
                                    ),
                                  ),
                                  child: Text(
                                    'F${entry.key + 1}: ${score.toStringAsFixed(3)}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: violentFrame ? Colors.red.shade800 : Colors.green.shade800,
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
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
