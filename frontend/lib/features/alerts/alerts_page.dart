import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import 'alerts_repository.dart';

class AlertsPage extends ConsumerStatefulWidget {
  const AlertsPage({super.key});
  @override
  ConsumerState<AlertsPage> createState() => _AlertsPageState();
}

class _AlertsPageState extends ConsumerState<AlertsPage> {
  late Future<List<Map<String, dynamic>>> _future;
  bool _unreadOnly = false;
  @override
  void initState() { super.initState(); _future = _load(); }
  Future<List<Map<String, dynamic>>> _load() => ref.read(alertsRepositoryProvider).list(unreadOnly: _unreadOnly);
  void _refresh() => setState(() => _future = _load());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Alerts'), actions: [
        TextButton(onPressed: () async { await ref.read(alertsRepositoryProvider).markAllRead(); _refresh(); }, child: const Text('Mark all read')),
        IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh)),
      ]),
      body: Column(children: [
        SwitchListTile(title: const Text('Unread only'), value: _unreadOnly, onChanged: (v) { setState(() => _unreadOnly = v); _refresh(); }),
        Expanded(
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
              if (snap.hasError) { final e = snap.error; return Center(child: Text(e is ApiException ? e.message : '$e')); }
              final items = snap.data ?? [];
              if (items.isEmpty) return const Center(child: Text('No alerts.'));
              return ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, i) {
                  final a = items[i];
                  final read = a['status'] == 'READ';
                  return Card(
                    color: read ? Colors.white : Colors.green.shade50,
                    child: ListTile(
                      leading: Icon(Icons.notifications_active_outlined, color: read ? Colors.grey : Colors.green.shade700),
                      title: Text('${a['title'] ?? ''}', style: TextStyle(fontWeight: read ? FontWeight.normal : FontWeight.w700)),
                      subtitle: Text('${a['message'] ?? ''}\n${a['channel']} • ${a['status']} • ${a['created_at'] ?? ''}'),
                      isThreeLine: true,
                      trailing: read ? null : TextButton(onPressed: () async { await ref.read(alertsRepositoryProvider).markRead(a['id'] as int); _refresh(); }, child: const Text('Read')),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ]),
    );
  }
}
