import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../auth/auth_controller.dart';

class LandingPage extends ConsumerWidget {
  const LandingPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loggedIn = ref.watch(authControllerProvider).value != null;

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              _Header(loggedIn: loggedIn),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1100),
                  child: Column(
                    children: [
                      const SizedBox(height: 24),
                      const Icon(Icons.shield_rounded,
                          size: 72, color: AppColors.primary),
                      const SizedBox(height: 16),
                      Text(
                        'AI-Powered Campus Surveillance',
                        textAlign: TextAlign.center,
                        style: Theme.of(context)
                            .textTheme
                            .headlineMedium
                            ?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: AppColors.textDark,
                            ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Monitor campus cameras, detect suspicious activity in real time, '
                        'and respond faster with AI-assisted alerts and incident tracking.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                              color: Colors.black87,
                              height: 1.5,
                            ),
                      ),
                      const SizedBox(height: 24),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        alignment: WrapAlignment.center,
                        children: [
                          FilledButton.icon(
                            onPressed: () => context
                                .go(loggedIn ? '/home' : '/login'),
                            icon: const Icon(Icons.arrow_forward_rounded),
                            label: Text(
                                loggedIn ? 'Open Dashboard' : 'Login / Sign up'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => context.push('/detect'),
                            icon: const Icon(Icons.science_outlined),
                            label: const Text('Test Fight / Violence Detection'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 36),
                      _FeatureGrid(),
                      const SizedBox(height: 28),
                      _InfoBanner(),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.loggedIn});
  final bool loggedIn;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1100),
        child: Row(
          children: [
            const Icon(Icons.shield_rounded, color: AppColors.primary, size: 32),
            const SizedBox(width: 10),
            const Text(
              'Campus Sentinel',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: AppColors.textDark,
              ),
            ),
            const Spacer(),
            TextButton(
              onPressed: () => context.push('/detect'),
              child: const Text('Test Detection'),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: () => context.go(loggedIn ? '/home' : '/login'),
              child: Text(loggedIn ? 'Dashboard' : 'Login'),
            ),
          ],
        ),
      ),
    );
  }
}

class _FeatureGrid extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    const items = [
      _Feature(
        icon: Icons.videocam_outlined,
        title: 'Live Monitoring',
        desc: 'View camera feeds and monitor campus areas from one dashboard.',
      ),
      _Feature(
        icon: Icons.sports_kabaddi_outlined,
        title: 'Fight / Violence Classification',
        desc: 'Classify uploaded images or videos with the trained violence model.',
      ),
      _Feature(
        icon: Icons.warning_amber_rounded,
        title: 'Smart Alerts',
        desc: 'Get alerts for suspicious events like intrusion, crowding, or violence.',
      ),
      _Feature(
        icon: Icons.history_rounded,
        title: 'Incident Logs',
        desc: 'Store and review incidents with timestamps, camera, and evidence.',
      ),
    ];

    return LayoutBuilder(builder: (context, constraints) {
      final wide = constraints.maxWidth > 700;
      return GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: items.length,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: wide ? 4 : 2,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
          childAspectRatio: wide ? 0.95 : 1.0,
        ),
        itemBuilder: (context, i) => _FeatureCard(item: items[i]),
      );
    });
  }
}

class _Feature {
  const _Feature({required this.icon, required this.title, required this.desc});
  final IconData icon;
  final String title;
  final String desc;
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard({required this.item});
  final _Feature item;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white,
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(item.icon, size: 38, color: AppColors.primary),
            const SizedBox(height: 14),
            Text(item.title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                    color: AppColors.textDark)),
            const SizedBox(height: 8),
            Text(item.desc,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.black87, height: 1.35)),
          ],
        ),
      ),
    );
  }
}

class _InfoBanner extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.primaryDark,
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Column(
        children: [
          Text(
            'Built for university campus security',
            style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
          ),
          SizedBox(height: 8),
          Text(
            'Login is optional for demo/testing. Authorized staff can sign in to access the full dashboard and incident workflows.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white70, height: 1.4),
          ),
        ],
      ),
    );
  }
}
