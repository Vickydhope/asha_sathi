import 'package:go_router/go_router.dart';

import '../../features/intake/presentation/pages/connect_page.dart';

/// Every screen. Navigate with `context.goNamed(AppRoute.x.name)` only.
/// The whole app is one page: the visit runs inline, details and settings are pop-ups.
enum AppRoute {
  connect('/');

  const AppRoute(this.path);
  final String path;
}

GoRouter buildRouter() => GoRouter(
  initialLocation: AppRoute.connect.path,
  // Old links (/intake, /visits/…) land on the single page.
  redirect: (_, state) =>
      state.uri.path == AppRoute.connect.path ? null : AppRoute.connect.path,
  routes: [
    GoRoute(
      path: AppRoute.connect.path,
      name: AppRoute.connect.name,
      builder: (_, _) => const ConnectPage(),
    ),
  ],
);
