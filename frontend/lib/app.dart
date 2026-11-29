// ignore: deprecated_member_use, a2ui_flutter renders with flutter/material (not material_ui)
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'core/di/injection.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/intake/presentation/bloc/home_bloc.dart';
import 'features/intake/presentation/bloc/intake_bloc.dart';

class IntakeApp extends StatelessWidget {
  IntakeApp({super.key});

  final _router = buildRouter();

  @override
  Widget build(BuildContext context) => MultiBlocProvider(
    providers: [
      BlocProvider(create: (_) => getIt<IntakeBloc>()),
      BlocProvider(
        create: (_) => getIt<HomeBloc>()..add(const HomeRefreshRequested()),
      ),
    ],
    child: MaterialApp.router(
      title: 'ANC विज़िट सहायक · ANC visit assistant',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      routerConfig: _router,
    ),
  );
}
