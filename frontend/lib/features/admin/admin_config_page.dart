import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../core/theme.dart';
import '../cameras/cameras_repository.dart';
import 'admin_repository.dart';

class AdminConfigPage extends ConsumerStatefulWidget {
  const AdminConfigPage({super.key});
  @override
  ConsumerState<AdminConfigPage> createState() => _AdminConfigPageState();
}

class _AdminConfigPageState extends ConsumerState<AdminConfigPage> with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  @override
  void initState() { super.initState(); _tabs = TabController(length: 4, vsync: this); }
  @override
  void dispose() { _tabs.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin / Config'),
        bottom: TabBar(controller: _tabs, isScrollable: true, tabs: const [
          Tab(text: 'Users & Roles'),
          Tab(text: 'Zones'),
          Tab(text: 'Detection Settings'),
          Tab(text: 'Audit Logs'),
        ]),
      ),
      body: TabBarView(controller: _tabs, children: const [
        _UsersTab(),
        _ZonesTab(),
        _SettingsTab(),
        _AuditTab(),
      ]),
    );
  }
}

class _UsersTab extends ConsumerStatefulWidget {
  const _UsersTab();
  @override
  ConsumerState<_UsersTab> createState() => _UsersTabState();
}
class _UsersTabState extends ConsumerState<_UsersTab> {
  late Future<List<Map<String, dynamic>>> _future;
  @override
  void initState() { super.initState(); _future = ref.read(adminRepositoryProvider).listUsers(); }
  void _refresh() => setState(() => _future = ref.read(adminRepositoryProvider).listUsers());

  Future<void> _assignRole(int userId) async {
    final roles = await ref.read(adminRepositoryProvider).listRoles();
    final roleCode = await showDialog<String>(context: context, builder: (context) {
      return SimpleDialog(title: const Text('Assign role'), children: [
        for (final r in roles)
          SimpleDialogOption(onPressed: () => Navigator.pop(context, r['code'].toString()), child: Text('${r['code']} — ${r['name']}')),
      ]);
    });
    if (roleCode == null) return;
    try {
      await ref.read(adminRepositoryProvider).assignRole(userId, roleCode);
      _refresh();
    } on ApiException catch (e) { if (mounted) _msg(e.message); }
  }

  Future<void> _toggleActive(Map<String, dynamic> user) async {
    try {
      await ref.read(adminRepositoryProvider).patchUser(user['id'] as int, {'is_active': !(user['is_active'] == true)});
      _refresh();
    } on ApiException catch (e) { if (mounted) _msg(e.message); }
  }

  void _msg(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snap.hasError) return Center(child: Text('${snap.error}'));
        final users = snap.data ?? [];
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: users.length + 1,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (context, i) {
            if (i == 0) return Row(children: [const Text('Users', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)), const Spacer(), IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh))]);
            final u = users[i - 1];
            final roles = ((u['role_codes'] as List?) ?? []).join(', ');
            return Card(color: Colors.white, child: ListTile(
              title: Text('${u['username']} (${u['email']})'),
              subtitle: Text('Roles: ${roles.isEmpty ? 'none' : roles}\nActive: ${u['is_active']}'),
              isThreeLine: true,
              trailing: Wrap(spacing: 8, children: [
                TextButton(onPressed: () => _assignRole(u['id'] as int), child: const Text('Assign role')),
                TextButton(onPressed: () => _toggleActive(u), child: Text(u['is_active'] == true ? 'Deactivate' : 'Activate')),
              ]),
            ));
          },
        );
      },
    );
  }
}

class _ZonesTab extends ConsumerStatefulWidget { const _ZonesTab(); @override ConsumerState<_ZonesTab> createState() => _ZonesTabState(); }
class _ZonesTabState extends ConsumerState<_ZonesTab> {
  late Future<List<Map<String, dynamic>>> _future;
  @override void initState() { super.initState(); _future = ref.read(adminRepositoryProvider).listZones(); }
  void _refresh() => setState(() => _future = ref.read(adminRepositoryProvider).listZones());

  Future<void> _create() async {
    final cameras = await ref.read(camerasRepositoryProvider).list();
    int? cameraId = cameras.isNotEmpty ? cameras.first.id : null;
    final name = TextEditingController();
    final points = TextEditingController(text: '[{"x":0.1,"y":0.1},{"x":0.9,"y":0.1},{"x":0.9,"y":0.9},{"x":0.1,"y":0.9}]');
    String zoneType = 'RESTRICTED';
    final ok = await showDialog<bool>(context: context, builder: (context) => StatefulBuilder(builder: (context, setLocal) => AlertDialog(
      title: const Text('Create zone'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        DropdownButtonFormField<int>(initialValue: cameraId, items: cameras.map((c) => DropdownMenuItem(value: c.id, child: Text('${c.code} - ${c.name}'))).toList(), onChanged: (v) => setLocal(() => cameraId = v), decoration: const InputDecoration(labelText: 'Camera')),
        TextField(controller: name, decoration: const InputDecoration(labelText: 'Zone name')),
        DropdownButtonFormField<String>(initialValue: zoneType, items: const [DropdownMenuItem(value: 'RESTRICTED', child: Text('RESTRICTED')), DropdownMenuItem(value: 'MONITORING', child: Text('MONITORING')), DropdownMenuItem(value: 'LOITERING', child: Text('LOITERING')), DropdownMenuItem(value: 'CROWD', child: Text('CROWD'))], onChanged: (v) => setLocal(() => zoneType = v ?? 'RESTRICTED'), decoration: const InputDecoration(labelText: 'Zone type')),
        TextField(controller: points, minLines: 3, maxLines: 6, decoration: const InputDecoration(labelText: 'Geometry JSON (points)')),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Create'))],
    )));
    if (ok != true || cameraId == null) return;
    try {
      final geometry = jsonDecode(points.text);
      await ref.read(adminRepositoryProvider).createZone({'camera': cameraId, 'name': name.text.trim(), 'zone_type': zoneType, 'geometry': geometry, 'is_active': true});
      _refresh();
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed: $e'))); }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snap.hasError) return Center(child: Text('${snap.error}'));
        final zones = snap.data ?? [];
        return ListView(padding: const EdgeInsets.all(16), children: [
          Row(children: [const Text('Zones', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)), const Spacer(), IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh)), FilledButton(onPressed: _create, child: const Text('Add zone'))]),
          const SizedBox(height: 8),
          for (final z in zones)
            Card(color: Colors.white, child: ListTile(
              title: Text('${z['name']} (${z['zone_type']})'),
              subtitle: Text('Camera: ${z['camera_code'] ?? z['camera']}  •  Active: ${z['is_active']}'),
              trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () async { await ref.read(adminRepositoryProvider).deleteZone(z['id'] as int); _refresh(); }),
            )),
        ]);
      },
    );
  }
}

class _SettingsTab extends ConsumerStatefulWidget { const _SettingsTab(); @override ConsumerState<_SettingsTab> createState() => _SettingsTabState(); }
class _SettingsTabState extends ConsumerState<_SettingsTab> {
  late Future<List<Map<String, dynamic>>> _future;
  @override void initState() { super.initState(); _future = ref.read(adminRepositoryProvider).listSettings(); }
  void _refresh() => setState(() => _future = ref.read(adminRepositoryProvider).listSettings());

  Future<void> _createGlobal() async {
    try {
      await ref.read(adminRepositoryProvider).createSetting({
        'scope_type': 'GLOBAL',
        'camera': null,
        'person_confidence': 0.4,
        'crowd_threshold': 10,
        'loiter_seconds': 60,
        'alert_cooldown_seconds': 30,
        'enabled_events': ['PERSON_DETECTED', 'CROWD', 'INTRUSION', 'LOITERING'],
        'is_active': true,
      });
      _refresh();
    } on ApiException catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message))); }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snap.hasError) return Center(child: Text('${snap.error}'));
        final items = snap.data ?? [];
        return ListView(padding: const EdgeInsets.all(16), children: [
          Row(children: [const Text('Detection Settings', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)), const Spacer(), IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh)), FilledButton(onPressed: _createGlobal, child: const Text('Add global default'))]),
          const SizedBox(height: 8),
          for (final s in items)
            Card(color: Colors.white, child: ListTile(
              title: Text('${s['scope_type']} ${s['camera_code'] ?? ''}'),
              subtitle: Text('person_confidence=${s['person_confidence']}  crowd=${s['crowd_threshold']}  loiter=${s['loiter_seconds']}s  cooldown=${s['alert_cooldown_seconds']}s\nevents=${s['enabled_events']}'),
            )),
          if (items.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No settings yet. Add a global default for person/rule features.')),
        ]);
      },
    );
  }
}

class _AuditTab extends ConsumerStatefulWidget { const _AuditTab(); @override ConsumerState<_AuditTab> createState() => _AuditTabState(); }
class _AuditTabState extends ConsumerState<_AuditTab> {
  late Future<List<Map<String, dynamic>>> _future;
  @override void initState() { super.initState(); _future = ref.read(adminRepositoryProvider).listAuditLogs(); }
  void _refresh() => setState(() => _future = ref.read(adminRepositoryProvider).listAuditLogs());
  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snap.hasError) return Center(child: Text('${snap.error}'));
        final items = snap.data ?? [];
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: items.length + 1,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (context, i) {
            if (i == 0) return Row(children: [const Text('Audit Logs', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)), const Spacer(), IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh))]);
            final a = items[i - 1];
            return Card(color: Colors.white, child: ListTile(
              title: Text('${a['action']} — ${a['entity_type']} ${a['entity_id'] ?? ''}'),
              subtitle: Text('${a['summary'] ?? ''}\nby ${a['actor_username'] ?? 'system'} at ${a['created_at'] ?? ''}'),
              isThreeLine: true,
            ));
          },
        );
      },
    );
  }
}
