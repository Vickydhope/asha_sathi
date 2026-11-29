// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format width=80

// **************************************************************************
// InjectableConfigGenerator
// **************************************************************************

// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes

import 'package:a2ui_core/a2ui_core.dart' as _i362;
import 'package:a2ui_flutter/a2ui_flutter.dart' as _i235;
import 'package:dio/dio.dart' as _i361;
import 'package:get_it/get_it.dart' as _i174;
import 'package:injectable/injectable.dart' as _i526;
import 'package:intake_app/core/di/injection.dart' as _i369;
import 'package:intake_app/features/intake/domain/repositories/connection_repository.dart'
    as _i276;
import 'package:intake_app/features/intake/domain/repositories/intake_session_repository.dart'
    as _i870;
import 'package:intake_app/features/intake/domain/repositories/visit_history_repository.dart'
    as _i0;
import 'package:intake_app/features/intake/presentation/bloc/home_bloc.dart'
    as _i627;
import 'package:intake_app/features/intake/presentation/bloc/intake_bloc.dart'
    as _i457;
import 'package:shared_preferences/shared_preferences.dart' as _i460;

extension GetItInjectableX on _i174.GetIt {
  // initializes the registration of main-scope dependencies inside of GetIt
  Future<_i174.GetIt> init({
    String? environment,
    _i526.EnvironmentFilter? environmentFilter,
  }) async {
    final gh = _i526.GetItHelper(this, environment, environmentFilter);
    final appModule = _$AppModule();
    await gh.factoryAsync<_i460.SharedPreferences>(
      () => appModule.prefs(),
      preResolve: true,
    );
    gh.lazySingleton<_i361.Dio>(() => appModule.dio());
    gh.lazySingleton<_i276.ConnectionRepository>(
      () => appModule.connectionRepository(gh<_i361.Dio>()),
    );
    gh.lazySingleton<_i0.VisitHistoryRepository>(
      () => appModule.visitHistoryRepository(gh<_i361.Dio>()),
    );
    gh.lazySingleton<_i0.ProfileRepository>(
      () => appModule.profileRepository(gh<_i460.SharedPreferences>()),
    );
    gh.lazySingleton<
      _i870.IntakeSessionRepository<
        _i362.SurfaceModel<_i235.ComponentImplementation>
      >
    >(() => appModule.intakeSession(gh<_i0.ProfileRepository>()));
    gh.factory<_i627.HomeBloc>(
      () => _i627.HomeBloc(
        gh<_i0.VisitHistoryRepository>(),
        gh<_i0.ProfileRepository>(),
      ),
    );
    gh.factory<_i457.IntakeBloc>(
      () => _i457.IntakeBloc(
        gh<
          _i870.IntakeSessionRepository<
            _i362.SurfaceModel<_i235.ComponentImplementation>
          >
        >(),
        gh<_i276.ConnectionRepository>(),
        gh<_i0.ProfileRepository>(),
      ),
    );
    return this;
  }
}

class _$AppModule extends _i369.AppModule {}
