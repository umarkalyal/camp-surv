import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_client.dart';
import 'incident_models.dart';
import 'incidents_repository.dart';

class IncidentsListPage extends ConsumerStatefulWidget {
  const IncidentsListPage({super.key});

  @override
  ConsumerState<IncidentsListPage> createState() => _IncidentsListPageState();
}

class _IncidentsListPageState extends ConsumerState<IncidentsListPage> {
  late Future<List<IncidentItem>> _future;
  final _search = TextEditingController();
  String _status = '';
  String _type = '';

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<List<IncidentItem>> _load() => ref.read(incidentsRepositoryProvider).list(
        status: _status.isEmpty ? null : _status,
        type: _type.isEmpty ? null : _type,
        search: _search.text,
      );

  void _refresh() => setState(() => _future = _load());

  Color _severityColor(String s) {
    switch (s) {
      case 'CRITICAL':
        return Colors.red.shade700;
      case 'HIGH':
        return Colors.orange.shade700;
      case 'MEDIUM':
        return Colors.amber.shade800;
      default:
        return Colors.blueGrey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Incident Logs'), actions: [IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh))]),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final changed = await context.push<bool>('/incidents/new');
          if (changed == true) _refresh();
        },
        icon: const Icon(Icons.add),
        label: const Text('Log incident'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          Wrap(spacing: 12, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
            SizedBox(
              width: 320,
              child: TextField(
                controller: _search,
                decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search description...', border: OutlineInputBorder(), isDense: true),
                onSubmitted: (_) => _refresh(),
              ),
            ),
            DropdownButton<String>(value: _status, items: const [
              DropdownMenuItem(value: '', child: Text('All statuses')),
              DropdownMenuItem(value: 'OPEN', child: Text('Open')),
              DropdownMenuItem(value: 'ACKNOWLEDGED', child: Text('Acknowledged')),
              DropdownMenuItem(value: 'RESOLVED', child: Text('Resolved')),
              DropdownMenuItem(value: 'FALSE_POSITIVE', child: Text('False positive')),
            ], onChanged: (v) { setState(() => _status = v ?? ''); _refresh(); }),
            DropdownButton<String>(value: _type, items: const [
              DropdownMenuItem(value: '', child: Text('All types')),
              DropdownMenuItem(value: 'VIOLENCE', child: Text('Violence')),
              DropdownMenuItem(value: 'INTRUSION', child: Text('Intrusion')),
              DropdownMenuItem(value: 'CROWD', child: Text('Crowd')),
              DropdownMenuItem(value: 'LOITERING', child: Text('Loitering')),
              DropdownMenuItem(value: 'PERSON_DETECTED', child: Text('Person detected')),
            ], onChanged: (v) { setState(() => _type = v ?? ''); _refresh(); }),
            FilledButton(onPressed: _refresh, child: const Text('Apply')),
          ]),
          const SizedBox(height: 16),
          Expanded(
            child: FutureBuilder<List<IncidentItem>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
                if (snapshot.hasError) {
                  final err = snapshot.error;
                  return Center(child: Text(err is ApiException ? err.message : err.toString()));
                }
                final items = snapshot.data ?? [];
                if (items.isEmpty) return const Center(child: Text('No incidents found.'));
                return ListView.separated(
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final it = items[i];
                    return Card(
                      color: Colors.white,
                      child: ListTile(
                        leading: Icon(Icons.warning_amber_rounded, color: _severityColor(it.severity)),
                        title: Text('#${it.id} ${it.type} — ${it.cameraCode}', style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text('${it.cameraName} • ${it.status} • ${it.severity}\n${it.description.isEmpty ? '(no description)' : it.description}'),
                        isThreeLine: true,
                        trailing: it.snapshotUrl != null ? const Icon(Icons.attachment) : null,
                        onTap: () async {
                          final changed = await context.push<bool>('/incidents/${it.id}');
                          if (changed == true) _refresh();
                        },
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ]),
      ),
    );
  }
}
