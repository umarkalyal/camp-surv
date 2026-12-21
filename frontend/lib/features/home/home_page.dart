import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config.dart';
import '../../core/theme.dart';
import '../auth/auth_controller.dart';
import '../cameras/camera_models.dart';
import '../cameras/cameras_repository.dart';
import 'mjpeg_view.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  Future<List<CameraItem>> _loadCameras(WidgetRef ref) {
    return ref.read(camerasRepositoryProvider).list();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).value;

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.shield_rounded, color: AppColors.primary),
            SizedBox(width: 8),
            Text('Campus Sentinel', style: TextStyle(fontWeight: FontWeight.w800)),
          ],
        ),
        actions: [
          if (user != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Center(
                child: Text(
                  user.displayName,
                  style: const TextStyle(color: Colors.black87),
                ),
              ),
            ),
          TextButton.icon(
            onPressed: () async {
              await ref.read(authControllerProvider.notifier).logout();
              if (context.mounted) context.go('/');
            },
            icon: const Icon(Icons.logout),
            label: const Text('Logout'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Welcome${user == null ? '' : ', ${user.displayName}'}',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.textDark,
                      ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Live camera monitoring',
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: Colors.black54),
                ),
                const SizedBox(height: 24),
                FutureBuilder<List<CameraItem>>(
                  future: _loadCameras(ref),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Card(
                        child: Padding(
                          padding: EdgeInsets.all(32),
                          child: Center(child: CircularProgressIndicator()),
                        ),
                      );
                    }

                    final cameras = snapshot.data ?? [];
                    if (cameras.isEmpty) {
                      return Card(
                        color: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('No camera configured', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                              const SizedBox(height: 8),
                              const Text('Add a camera to show the live feed on the main screen.'),
                              const SizedBox(height: 16),
                              FilledButton.icon(
                                onPressed: () => context.push('/cameras'),
                                icon: const Icon(Icons.videocam_outlined),
                                label: const Text('Go to Camera Setup'),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    final camera = cameras.first;
                    final streamUrl = '${AppConfig.apiBase}/api/cameras/${camera.id}/live.mjpg';

                    return Card(
                      color: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        camera.name,
                                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.textDark),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${camera.code} • ${camera.locationName} • ${camera.status}',
                                        style: const TextStyle(color: Colors.black54),
                                      ),
                                    ],
                                  ),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => context.push('/cameras'),
                                  icon: const Icon(Icons.settings_outlined),
                                  label: const Text('Camera Setup'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: AspectRatio(
                                aspectRatio: 16 / 9,
                                child: Container(
                                  color: Colors.black,
                                  child: MjpegView(url: streamUrl),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            SelectableText(
                              streamUrl,
                              style: const TextStyle(color: Colors.black45, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 24),
                Text(
                  'Main Actions',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800, color: AppColors.textDark),
                ),
                const SizedBox(height: 12),
                LayoutBuilder(builder: (context, constraints) {
                  final wide = constraints.maxWidth > 900;
                  return GridView.count(
                    crossAxisCount: wide ? 3 : 1,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                    childAspectRatio: wide ? 1.5 : 2.2,
                    children: [
                      _DashboardCard(
                        icon: Icons.assignment_outlined,
                        title: 'Logging',
                        subtitle: 'View incidents, evidence, and event history',
                        onTap: () => context.push('/incidents'),
                      ),
                      _DashboardCard(
                        icon: Icons.science_outlined,
                        title: 'Model Tests',
                        subtitle: 'Open person, fight, and violence test pages',
                        onTap: () => context.push('/model-tests'),
                      ),
                      _DashboardCard(
                        icon: Icons.notifications_active_outlined,
                        title: 'Alerts',
                        subtitle: 'Review generated alerts',
                        onTap: () => context.push('/alerts'),
                      ),
                    ],
                  );
                }),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DashboardCard extends StatelessWidget {
  const _DashboardCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white,
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 40, color: AppColors.primary),
              const SizedBox(height: 14),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: AppColors.textDark),
              ),
              const SizedBox(height: 8),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.black87, height: 1.3),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
