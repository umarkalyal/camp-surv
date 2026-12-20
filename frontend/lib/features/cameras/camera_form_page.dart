import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_client.dart';
import 'camera_models.dart';
import 'cameras_repository.dart';

class CameraFormPage extends ConsumerStatefulWidget {
  const CameraFormPage({super.key, this.cameraId});
  final int? cameraId;

  @override
  ConsumerState<CameraFormPage> createState() => _CameraFormPageState();
}

class _CameraFormPageState extends ConsumerState<CameraFormPage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _code = TextEditingController();
  final _location = TextEditingController();
  final _description = TextEditingController();
  final _streamUrl = TextEditingController();
  String _streamType = 'RTSP';
  String _status = 'INACTIVE';
  bool _isActive = true;
  bool _loading = false;
  late bool _loadingInitial;
  String? _error;
  CameraItem? _loaded;

  bool get _isEdit => widget.cameraId != null;

  @override
  void initState() {
    super.initState();
    _loadingInitial = _isEdit;
    if (_isEdit) _loadCamera();
  }

  Future<void> _loadCamera() async {
    setState(() => _loadingInitial = true);
    try {
      final camera = await ref.read(camerasRepositoryProvider).getById(widget.cameraId!);
      _loaded = camera;
      _name.text = camera.name;
      _code.text = camera.code;
      _location.text = camera.locationName;
      _description.text = camera.description;
      _streamUrl.text = camera.streamUrl ?? '';
      _streamType = camera.streamType;
      _status = camera.status;
      _isActive = camera.isActive;
    } on ApiException catch (e) {
      _error = e.message;
    } finally {
      if (mounted) setState(() => _loadingInitial = false);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    _location.dispose();
    _description.dispose();
    _streamUrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    final body = {
      'name': _name.text.trim(),
      'code': _code.text.trim().toUpperCase(),
      'location_name': _location.text.trim(),
      'description': _description.text.trim(),
      'stream_url': _streamUrl.text.trim(),
      'stream_type': _streamType,
      'status': _status,
      'is_active': _isActive,
    };
    try {
      if (_isEdit) {
        await ref.read(camerasRepositoryProvider).update(widget.cameraId!, body);
      } else {
        await ref.read(camerasRepositoryProvider).create(body);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_isEdit ? 'Camera updated.' : 'Camera created.')),
        );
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
      appBar: AppBar(title: Text(_isEdit ? 'Edit Camera' : 'Add Camera')),
      body: _loadingInitial
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: Card(
                    color: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Form(
                        key: _form,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (_error != null)
                              Container(
                                margin: const EdgeInsets.only(bottom: 12),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(8)),
                                child: Text(_error!, style: TextStyle(color: Colors.red.shade800)),
                              ),
                            TextFormField(
                              controller: _name,
                              decoration: const InputDecoration(labelText: 'Camera name', border: OutlineInputBorder()),
                              validator: (v) => (v == null || v.trim().isEmpty) ? 'Name is required' : null,
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _code,
                              decoration: const InputDecoration(
                                labelText: 'Camera code (unique)',
                                hintText: 'e.g. CAM-GATE-01',
                                border: OutlineInputBorder(),
                              ),
                              validator: (v) => (v == null || v.trim().isEmpty) ? 'Code is required' : null,
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _location,
                              decoration: const InputDecoration(labelText: 'Location', border: OutlineInputBorder()),
                              validator: (v) => (v == null || v.trim().isEmpty) ? 'Location is required' : null,
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _streamUrl,
                              decoration: const InputDecoration(
                                labelText: 'Stream URL',
                                hintText: 'rtsp://..., http://..., or 0 for webcam',
                                border: OutlineInputBorder(),
                              ),
                              validator: (v) => (v == null || v.trim().isEmpty) ? 'Stream URL is required' : null,
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _description,
                              minLines: 2,
                              maxLines: 4,
                              decoration: const InputDecoration(labelText: 'Description (optional)', border: OutlineInputBorder()),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: DropdownButtonFormField<String>(
                                    initialValue: _streamType,
                                    decoration: const InputDecoration(labelText: 'Stream type', border: OutlineInputBorder()),
                                    items: const [
                                      DropdownMenuItem(value: 'RTSP', child: Text('RTSP')),
                                      DropdownMenuItem(value: 'HTTP', child: Text('HTTP')),
                                      DropdownMenuItem(value: 'FILE', child: Text('File')),
                                      DropdownMenuItem(value: 'WEBCAM', child: Text('Webcam')),
                                    ],
                                    onChanged: (v) => setState(() => _streamType = v ?? 'RTSP'),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: DropdownButtonFormField<String>(
                                    initialValue: _status,
                                    decoration: const InputDecoration(labelText: 'Status', border: OutlineInputBorder()),
                                    items: const [
                                      DropdownMenuItem(value: 'ACTIVE', child: Text('Active')),
                                      DropdownMenuItem(value: 'INACTIVE', child: Text('Inactive')),
                                      DropdownMenuItem(value: 'OFFLINE', child: Text('Offline')),
                                      DropdownMenuItem(value: 'ERROR', child: Text('Error')),
                                    ],
                                    onChanged: (v) => setState(() => _status = v ?? 'INACTIVE'),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Camera enabled'),
                              subtitle: const Text('Disabled cameras should not be used by monitoring workers.'),
                              value: _isActive,
                              onChanged: (v) => setState(() => _isActive = v),
                            ),
                            const SizedBox(height: 16),
                            FilledButton.icon(
                              onPressed: _loading ? null : _save,
                              icon: _loading
                                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                  : const Icon(Icons.save_outlined),
                              label: Text(_loading ? 'Saving...' : (_isEdit ? 'Update camera' : 'Create camera')),
                            ),
                            if (_isEdit && (_loaded?.createdByUsername != null)) ...[
                              const SizedBox(height: 12),
                              Text('Created by: ${_loaded!.createdByUsername}', style: const TextStyle(color: Colors.black54)),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}
