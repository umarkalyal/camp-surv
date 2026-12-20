import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/auth_controller.dart';
import '../features/auth/forgot_password_page.dart';
import '../features/auth/login_page.dart';
import '../features/auth/register_page.dart';
import '../features/cameras/camera_form_page.dart';
import '../features/cameras/cameras_list_page.dart';
import '../features/admin/admin_config_page.dart';
import '../features/alerts/alerts_page.dart';
import '../features/detection/fight_detection_page.dart';
import '../features/detection/person_detection_page.dart';
import '../features/detection/violence_predictor_page.dart';
import '../features/detection/model_tests_page.dart';
import '../features/home/home_page.dart';
import '../features/home/landing_page.dart';
import '../features/incidents/incident_detail_page.dart';
import '../features/incidents/incident_form_page.dart';
import '../features/incidents/incidents_list_page.dart';
import '../features/monitoring/live_monitoring_page.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen(authControllerProvider, (previous, next) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    refreshListenable: refresh,
    initialLocation: '/',
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      if (auth.isLoading) return null;
      final loggedIn = auth.value != null;
      final loc = state.matchedLocation;

      const guestOnly = ['/login', '/register', '/forgot'];
      final isProtected = loc == '/home' || loc == '/cameras' || loc.startsWith('/cameras/') || loc == '/monitoring' || loc == '/incidents' || loc.startsWith('/incidents/') || loc == '/admin' || loc == '/alerts';

      if (loggedIn && guestOnly.contains(loc)) return '/home';
      if (!loggedIn && isProtected) return '/';
      return null;
    },
    routes: [
      GoRoute(path: '/', builder: (context, state) => const LandingPage()),
      GoRoute(path: '/login', builder: (context, state) => const LoginPage()),
      GoRoute(path: '/register', builder: (context, state) => const RegisterPage()),
      GoRoute(path: '/forgot', builder: (context, state) => const ForgotPasswordPage()),
      GoRoute(path: '/home', builder: (context, state) => const HomePage()),
      GoRoute(path: '/cameras', builder: (context, state) => const CamerasListPage()),
      GoRoute(path: '/cameras/new', builder: (context, state) => const CameraFormPage()),
      GoRoute(
        path: '/cameras/:id/edit',
        builder: (context, state) => CameraFormPage(
          cameraId: int.parse(state.pathParameters['id']!),
        ),
      ),
      GoRoute(path: '/monitoring', builder: (context, state) => const LiveMonitoringPage()),
      GoRoute(path: '/incidents', builder: (context, state) => const IncidentsListPage()),
      GoRoute(path: '/incidents/new', builder: (context, state) => const IncidentFormPage()),
      GoRoute(path: '/incidents/:id', builder: (context, state) => IncidentDetailPage(incidentId: int.parse(state.pathParameters['id']!))),
      GoRoute(path: '/admin', builder: (context, state) => const AdminConfigPage()),
      GoRoute(path: '/alerts', builder: (context, state) => const AlertsPage()),
      GoRoute(path: '/detect', builder: (context, state) => const FightDetectionPage()),
      GoRoute(path: '/detect/person', builder: (context, state) => const PersonDetectionPage()),
      GoRoute(path: '/detect/violence', builder: (context, state) => const ViolencePredictorPage()),
      GoRoute(path: '/model-tests', builder: (context, state) => const ModelTestsPage()),
    ],
  );
});
