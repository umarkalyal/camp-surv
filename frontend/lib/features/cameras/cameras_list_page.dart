import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_client.dart';
import '../../core/theme.dart';
import '../auth/auth_controller.dart';
import 'camera_models.dart';
import 'cameras_repository.dart';

class CamerasListPage extends ConsumerStatefulWidget {
  const CamerasListPage({super.key});

  @override
  ConsumerState<CamerasListPage> createState() => _CamerasListPageState();
}

class _CamerasListPageState extends ConsumerState<CamerasListPage> {
  late Future<List<CameraItem>> _future;
  final _search = TextEditingController();
  String _status = '';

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

  Future<List<CameraItem>> _load() {
    return ref.read(camerasRepositoryProvider).list(
          search: _search.text,
          status: _status.isEmpty ? null : _status,
        );
  }

  void _refresh() {
    setState(() {
      _future = _load();
    });
  }

  bool get _canManage {
    final user = ref.read(authControllerProvider).value;
    return user?.roleCodes.contains('SYSTEM_ADMIN') ?? false;
  }

  Future<void> _delete(CameraItem camera) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete camera?'),
        content: Text('Delete ${camera.code} (${camera.name})? If it has incidents, it will be deactivated instead.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(camerasRepositoryProvider).delete(camera.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Camera deleted.')));
        _refresh();
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
        _refresh();
      }
    }
  }

  Future<void> _setStatus(CameraItem camera, String status) async {
    try {
      await ref.read(camerasRepositoryProvider).setStatus(camera.id, status);
      if (mounted) _refresh();
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final canManage = _canManage;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cameras'),
        actions: [
          IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh)),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: canManage
          ? FloatingActionButton.extended(
              onPressed: () async {
                final changed = await context.push<bool>('/cameras/new');
                if (changed == true) _refresh();
              },
              icon: const Icon(Icons.add),
              label: const Text('Add camera'),
            )
          : null,
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _search,
                    decoration: InputDecoration(
                      hintText: 'Search by name, code, location...',
                      prefixIcon: const Icon(Icons.search),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      isDense: true,
                    ),
                    onSubmitted: (_) => _refresh(),
                  ),
                ),
                const SizedBox(width: 12),
                DropdownButton<String>(
                  value: _status,
                  items: const [
                    DropdownMenuItem(value: '', child: Text('All statuses')),
                    DropdownMenuItem(value: 'ACTIVE', child: Text('Active')),
                    DropdownMenuItem(value: 'INACTIVE', child: Text('Inactive')),
                    DropdownMenuItem(value: 'OFFLINE', child: Text('Offline')),
                    DropdownMenuItem(value: 'ERROR', child: Text('Error')),
                  ],
                  onChanged: (v) {
                    setState(() => _status = v ?? '');
                    _refresh();
                  },
                ),
                const SizedBox(width: 8),
                FilledButton(onPressed: _refresh, child: const Text('Search')),
              ],
            ),
            const SizedBox(height: 16),
            Expanded(
              child: FutureBuilder<List<CameraItem>>(
                future: _future,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    final err = snapshot.error;
                    return Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(err is ApiException ? err.message : err.toString(), textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          OutlinedButton(onPressed: _refresh, child: const Text('Retry')),
                        ],
                      ),
                    );
                  }
                  final items = snapshot.data ?? [];
                  if (items.isEmpty) {
                    return const Center(child: Text('No cameras found. Add one to get started.'));
                  }
                  return ListView.separated(
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, i) {
                      final c = items[i];
                      return Card(
                        color: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: c.isActive ? AppColors.primary : Colors.grey.shade400,
                            child: const Icon(Icons.videocam_outlined, color: Colors.white),
                          ),
                          title: Text('${c.code} — ${c.name}', style: const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text(
                            '${c.locationName}\n${c.streamType} • ${c.status}${c.isActive ? '' : ' • disabled'}',
                          ),
                          isThreeLine: true,
                          trailing: canManage
                              ? PopupMenuButton<String>(
                                  onSelected: (v) async {
                                    if (v == 'edit') {
                                      final changed = await context.push<bool>('/cameras/${c.id}/edit');
                                      if (changed == true) _refresh();
                                    } else if (v == 'delete') {
                                      _delete(c);
                                    } else if (v.startsWith('status:')) {
                                      _setStatus(c, v.split(':')[1]);
                                    }
                                  },
                                  itemBuilder: (context) => const [
                                    PopupMenuItem(value: 'edit', child: Text('Edit')),
                                    PopupMenuItem(value: 'status:ACTIVE', child: Text('Mark ACTIVE')),
                                    PopupMenuItem(value: 'status:OFFLINE', child: Text('Mark OFFLINE')),
                                    PopupMenuItem(value: 'status:INACTIVE', child: Text('Mark INACTIVE')),
                                    PopupMenuItem(value: 'delete', child: Text('Delete / Deactivate')),
                                  ],
                                )
                              : Chip(label: Text(c.status)),
                          onTap: canManage
                              ? () async {
                                  final changed = await context.push<bool>('/cameras/${c.id}/edit');
                                  if (changed == true) _refresh();
                                }
                              : null,
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
