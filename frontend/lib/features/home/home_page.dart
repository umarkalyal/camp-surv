import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../auth/auth_controller.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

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
                  'University campus security dashboard',
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: Colors.black54),
                ),
                const SizedBox(height: 24),
                LayoutBuilder(builder: (context, constraints) {
                  final wide = constraints.maxWidth > 900;
                  return GridView.count(
                    crossAxisCount: wide ? 4 : 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                    childAspectRatio: wide ? 1.2 : 1.1,
                    children: [
                      _DashboardCard(
                        icon: Icons.monitor_rounded,
                        title: 'Live Monitoring',
                        subtitle: 'View camera status and feed previews',
                        onTap: () => context.push('/monitoring'),
                      ),
                      _DashboardCard(
                        icon: Icons.videocam_outlined,
                        title: 'Camera Management',
                        subtitle: 'Add, edit, and configure cameras',
                        onTap: () => context.push('/cameras'),
                      ),
                      _DashboardCard(
                        icon: Icons.person_search_outlined,
                        title: 'Person Detection Test',
                        subtitle: 'Upload video/image and test YOLOv8n person model',
                        onTap: () => context.push('/detect/person'),
                        highlight: true,
                      ),
                      _DashboardCard(
                        icon: Icons.sports_kabaddi_outlined,
                        title: 'Fight / Violence Detection',
                        subtitle: 'Classify uploaded media with the trained violence model',
                        onTap: () => context.push('/detect'),
                      ),
                      _DashboardCard(
                        icon: Icons.shield_outlined,
                        title: 'Violence Predictor',
                        subtitle: 'Upload media and classify violence with the trained model',
                        onTap: () => context.push('/detect/violence'),
                      ),
                      _DashboardCard(
                        icon: Icons.notifications_active_outlined,
                        title: 'Alerts',
                        subtitle: 'Review security alerts and notifications',
                        onTap: () => context.push('/alerts'),
                      ),
                      _DashboardCard(
                        icon: Icons.assignment_outlined,
                        title: 'Incident Logs',
                        subtitle: 'Log incidents and review evidence',
                        onTap: () => context.push('/incidents'),
                      ),
                      _DashboardCard(
                        icon: Icons.admin_panel_settings_outlined,
                        title: 'Admin / Config',
                        subtitle: 'Users, roles, zones, settings, audit logs',
                        onTap: () => context.push('/admin'),
                      ),
                    ],
                  );
                }),
                const SizedBox(height: 24),
                Card(
                  color: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('System status (MVP placeholders)',
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: const [
                            _StatusChip(label: 'Cameras configured', value: '0'),
                            _StatusChip(label: 'Open incidents', value: '0'),
                            _StatusChip(label: 'Alerts today', value: '0'),
                            _StatusChip(label: 'Model status', value: 'Not loaded'),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showComingSoon(BuildContext context, String feature) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$feature will be connected in the next phase.')),
    );
  }
}

class _DashboardCard extends StatelessWidget {
  const _DashboardCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.highlight = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: highlight ? AppColors.primary : Colors.white,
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
              Icon(icon, size: 40, color: highlight ? Colors.white : AppColors.primary),
              const SizedBox(height: 14),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                  color: highlight ? Colors.white : AppColors.textDark,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: highlight ? Colors.white70 : Colors.black87,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.bgSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textDark)),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(color: Colors.black54)),
        ],
      ),
    );
  }
}
