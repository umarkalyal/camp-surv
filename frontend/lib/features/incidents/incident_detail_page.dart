import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../core/theme.dart';
import 'incident_models.dart';
import 'incidents_repository.dart';

class IncidentDetailPage extends ConsumerStatefulWidget {
  const IncidentDetailPage({super.key, required this.incidentId});
  final int incidentId;

  @override
  ConsumerState<IncidentDetailPage> createState() => _IncidentDetailPageState();
}

class _IncidentDetailPageState extends ConsumerState<IncidentDetailPage> {
  late Future<IncidentItem> _future;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<IncidentItem> _load() => ref.read(incidentsRepositoryProvider).getById(widget.incidentId);
  void _refresh() => setState(() => _future = _load());

  Future<void> _acknowledge() async {
    setState(() => _busy = true);
    try {
      await ref.read(incidentsRepositoryProvider).acknowledge(widget.incidentId);
      _refresh();
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resolve() async {
    final noteController = TextEditingController();
    bool falsePositive = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(builder: (context, setLocal) {
        return AlertDialog(
          title: const Text('Resolve incident'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: falsePositive,
              onChanged: (v) => setLocal(() => falsePositive = v ?? false),
              title: const Text('Mark as false positive'),
            ),
            TextField(controller: noteController, decoration: const InputDecoration(labelText: 'Resolution note (optional)', border: OutlineInputBorder()), maxLines: 3),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Resolve')),
          ],
        );
      }),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      await ref.read(incidentsRepositoryProvider).resolve(widget.incidentId, falsePositive: falsePositive, note: noteController.text.trim());
      _refresh();
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Incident #${widget.incidentId}'), actions: [IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh))]),
      body: FutureBuilder<IncidentItem>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (snapshot.hasError) {
            final err = snapshot.error;
            return Center(child: Text(err is ApiException ? err.message : err.toString()));
          }
          final it = snapshot.data!;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                color: Colors.white,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${it.type} • ${it.severity}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.textDark)),
                    const SizedBox(height: 8),
                    _row('Status', it.status),
                    _row('Camera', '${it.cameraCode} — ${it.cameraName}'),
                    _row('Location', it.cameraLocation),
                    _row('Occurred at', it.occurredAt ?? '-'),
                    _row('Confidence', it.confidence?.toString() ?? '-'),
                    _row('Description', it.description.isEmpty ? '-' : it.description),
                    _row('Acknowledged by', it.acknowledgedByUsername ?? '-'),
                    _row('Resolved by', it.resolvedByUsername ?? '-'),
                    _row('Resolution note', it.resolutionNote.isEmpty ? '-' : it.resolutionNote),
                    const SizedBox(height: 12),
                    Wrap(spacing: 12, runSpacing: 12, children: [
                      if (it.status == 'OPEN')
                        FilledButton.icon(onPressed: _busy ? null : _acknowledge, icon: const Icon(Icons.check), label: const Text('Acknowledge')),
                      if (it.status == 'OPEN' || it.status == 'ACKNOWLEDGED')
                        OutlinedButton.icon(onPressed: _busy ? null : _resolve, icon: const Icon(Icons.done_all), label: const Text('Resolve')),
                    ]),
                  ]),
                ),
              ),
              const SizedBox(height: 16),
              Card(
                color: Colors.white,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Evidence', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 12),
                    if (it.snapshotUrl == null && it.clipUrl == null) const Text('No evidence attached.'),
                    if (it.snapshotUrl != null) ...[
                      const Text('Snapshot:', style: TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.network(it.snapshotUrl!, height: 260, fit: BoxFit.cover, errorBuilder: (_, _, _) => Text('Could not load image: ${it.snapshotUrl}')),
                      ),
                      const SizedBox(height: 8),
                      SelectableText(it.snapshotUrl!, style: const TextStyle(fontSize: 12)),
                      const SizedBox(height: 12),
                    ],
                    if (it.clipUrl != null) ...[
                      const Text('Clip:', style: TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 8),
                      SelectableText(it.clipUrl!, style: const TextStyle(fontSize: 12)),
                      const SizedBox(height: 4),
                      const Text('Open this URL in a browser/player to review the clip.'),
                    ],
                  ]),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 130, child: Text('$label:', style: const TextStyle(fontWeight: FontWeight.w700))),
          Expanded(child: Text(value)),
        ]),
      );
}
