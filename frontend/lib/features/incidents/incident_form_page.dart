import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_client.dart';
import '../cameras/camera_models.dart';
import '../cameras/cameras_repository.dart';
import 'incidents_repository.dart';

class IncidentFormPage extends ConsumerStatefulWidget {
  const IncidentFormPage({super.key});

  @override
  ConsumerState<IncidentFormPage> createState() => _IncidentFormPageState();
}

class _IncidentFormPageState extends ConsumerState<IncidentFormPage> {
  final _form = GlobalKey<FormState>();
  final _description = TextEditingController();
  final _confidence = TextEditingController();
  String _type = 'VIOLENCE';
  String _severity = 'MEDIUM';
  int? _cameraId;
  PlatformFile? _snapshot;
  PlatformFile? _clip;
  bool _loading = false;
  String? _error;
  late Future<List<CameraItem>> _camerasFuture;

  @override
  void initState() {
    super.initState();
    _camerasFuture = ref.read(camerasRepositoryProvider).list();
  }

  @override
  void dispose() {
    _description.dispose();
    _confidence.dispose();
    super.dispose();
  }

  Future<void> _pickSnapshot() async {
    final picked = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: const ['jpg', 'jpeg', 'png'], withData: true);
    if (picked != null && picked.files.isNotEmpty) setState(() => _snapshot = picked.files.single);
  }

  Future<void> _pickClip() async {
    final picked = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: const ['mp4', 'avi', 'mov', 'mkv', 'webm'], withData: true);
    if (picked != null && picked.files.isNotEmpty) setState(() => _clip = picked.files.single);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_cameraId == null) {
      setState(() => _error = 'Select a camera.');
      return;
    }
    setState(() { _loading = true; _error = null; });
    try {
      final confText = _confidence.text.trim();
      final conf = confText.isEmpty ? null : double.tryParse(confText);
      if (confText.isNotEmpty && conf == null) {
        throw ApiException('Confidence must be a number between 0 and 1.');
      }
      await ref.read(incidentsRepositoryProvider).create(
            cameraId: _cameraId!,
            type: _type,
            severity: _severity,
            description: _description.text.trim(),
            confidence: conf,
            occurredAtIso: DateTime.now().toUtc().toIso8601String(),
            snapshot: _snapshot,
            clip: _clip,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Incident logged.')));
        context.pop(true);
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Log Incident')),
      body: FutureBuilder<List<CameraItem>>(
        future: _camerasFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (snapshot.hasError) return Center(child: Text('Failed to load cameras: ${snapshot.error}'));
          final cameras = snapshot.data ?? [];
          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Card(
                  color: Colors.white,
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Form(
                      key: _form,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        if (_error != null)
                          Container(padding: const EdgeInsets.all(12), margin: const EdgeInsets.only(bottom: 12), color: Colors.red.shade50, child: Text(_error!, style: TextStyle(color: Colors.red.shade800))),
                        DropdownButtonFormField<int>(
                          initialValue: _cameraId,
                          decoration: const InputDecoration(labelText: 'Camera', border: OutlineInputBorder()),
                          items: cameras.map((c) => DropdownMenuItem(value: c.id, child: Text('${c.code} — ${c.name}'))).toList(),
                          onChanged: (v) => setState(() => _cameraId = v),
                          validator: (v) => v == null ? 'Select a camera' : null,
                        ),
                        const SizedBox(height: 14),
                        DropdownButtonFormField<String>(
                          initialValue: _type,
                          decoration: const InputDecoration(labelText: 'Incident type', border: OutlineInputBorder()),
                          items: const [
                            DropdownMenuItem(value: 'VIOLENCE', child: Text('Violence')),
                            DropdownMenuItem(value: 'INTRUSION', child: Text('Intrusion')),
                            DropdownMenuItem(value: 'CROWD', child: Text('Crowd')),
                            DropdownMenuItem(value: 'LOITERING', child: Text('Loitering')),
                            DropdownMenuItem(value: 'PERSON_DETECTED', child: Text('Person detected')),
                          ],
                          onChanged: (v) => setState(() => _type = v ?? 'VIOLENCE'),
                        ),
                        const SizedBox(height: 14),
                        DropdownButtonFormField<String>(
                          initialValue: _severity,
                          decoration: const InputDecoration(labelText: 'Severity', border: OutlineInputBorder()),
                          items: const [
                            DropdownMenuItem(value: 'LOW', child: Text('Low')),
                            DropdownMenuItem(value: 'MEDIUM', child: Text('Medium')),
                            DropdownMenuItem(value: 'HIGH', child: Text('High')),
                            DropdownMenuItem(value: 'CRITICAL', child: Text('Critical')),
                          ],
                          onChanged: (v) => setState(() => _severity = v ?? 'MEDIUM'),
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _confidence,
                          decoration: const InputDecoration(labelText: 'Confidence (0 to 1, optional)', border: OutlineInputBorder()),
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _description,
                          minLines: 3,
                          maxLines: 5,
                          decoration: const InputDecoration(labelText: 'Description / notes', border: OutlineInputBorder()),
                        ),
                        const SizedBox(height: 16),
                        Wrap(spacing: 12, runSpacing: 12, children: [
                          OutlinedButton.icon(onPressed: _pickSnapshot, icon: const Icon(Icons.image_outlined), label: Text(_snapshot == null ? 'Attach snapshot' : 'Snapshot: ${_snapshot!.name}')),
                          OutlinedButton.icon(onPressed: _pickClip, icon: const Icon(Icons.movie_outlined), label: Text(_clip == null ? 'Attach clip' : 'Clip: ${_clip!.name}')),
                        ]),
                        const SizedBox(height: 20),
                        FilledButton.icon(
                          onPressed: _loading ? null : _save,
                          icon: _loading ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.save_outlined),
                          label: Text(_loading ? 'Saving...' : 'Save incident'),
                        ),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
