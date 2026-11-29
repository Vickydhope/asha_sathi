import 'package:a2ui_core/a2ui_core.dart';
import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/intake/data/connection_repository_impl.dart';
import '../../features/intake/data/intake_bridge.dart';
import '../../features/intake/data/visit_history_repository_impl.dart';
import '../../features/intake/domain/entities/intake_session.dart';
import '../../features/intake/domain/repositories/connection_repository.dart';
import '../../features/intake/domain/repositories/intake_session_repository.dart';
import '../../features/intake/domain/repositories/visit_history_repository.dart';
import '../../features/intake/presentation/catalog/anc_catalog.dart';
import 'injection.config.dart';

final GetIt getIt = GetIt.instance;

/// Token server. On web it defaults to same-origin `/api/token` (nginx proxy).
const String _tokenEndpoint = String.fromEnvironment(
  'TOKEN_ENDPOINT',
  defaultValue: '/api/token',
);

@InjectableInit()
Future<void> configureDependencies() => getIt.init();

/// `/api/token` -> `/api/`: the rest of the API lives next to the token endpoint.
Uri get _apiBase => Uri.base.resolve(_tokenEndpoint).resolve('./');

/// Composition root: the only place concrete types are chosen.
@module
abstract class AppModule {
  @lazySingleton
  Dio dio() => Dio(BaseOptions(connectTimeout: const Duration(seconds: 5)));

  @lazySingleton
  ConnectionRepository connectionRepository(Dio dio) =>
      ConnectionRepositoryImpl(dio, endpoint: Uri.base.resolve(_tokenEndpoint));

  @preResolve
  Future<SharedPreferences> prefs() => SharedPreferences.getInstance();

  @lazySingleton
  ProfileRepository profileRepository(SharedPreferences prefs) =>
      ProfileRepositoryImpl(prefs);

  @lazySingleton
  VisitHistoryRepository visitHistoryRepository(Dio dio) =>
      VisitHistoryRepositoryImpl(dio, apiBase: _apiBase);

  @lazySingleton
  IntakeSessionRepository<SurfaceModel<ComponentImplementation>>
  intakeSession(ProfileRepository profile) => IntakeBridge(
    catalogs: [ancCatalog()],
    language: profile.language ?? AppLanguage.hi,
  );
}
