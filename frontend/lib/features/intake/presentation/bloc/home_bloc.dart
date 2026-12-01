import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../domain/entities/visit_history.dart';
import '../../domain/repositories/visit_history_repository.dart';

sealed class HomeEvent {
  const HomeEvent();
}

/// Load profiles and this Saathi's recent visits (start screen opens, a visit ends).
final class HomeRefreshRequested extends HomeEvent {
  const HomeRefreshRequested();
}

/// Picked in Settings.
final class HomeProfileChosen extends HomeEvent {
  const HomeProfileChosen(this.ashaId);
  final String ashaId;
}

class HomeState {
  const HomeState({
    this.ashas = const [],
    this.ashaId,
    this.visits = const [],
    this.upcoming = const [],
    this.loading = false,
    this.voiceReady,
    this.error,
  });

  final List<AshaProfile> ashas;
  final String? ashaId;
  final List<VisitSummary> visits;

  /// Her due list (each woman's next visit), soonest and overdue first.
  final List<VisitSummary> upcoming;
  final bool loading;

  /// null = unknown yet; false = the server has no voice keys.
  final bool? voiceReady;
  final String? error;

  AshaProfile? get profile => ashas.where((a) => a.id == ashaId).firstOrNull;

  HomeState copyWith({
    List<AshaProfile>? ashas,
    String? ashaId,
    List<VisitSummary>? visits,
    List<VisitSummary>? upcoming,
    bool? loading,
    bool? voiceReady,
    String? Function()? error,
  }) => HomeState(
    ashas: ashas ?? this.ashas,
    ashaId: ashaId ?? this.ashaId,
    visits: visits ?? this.visits,
    upcoming: upcoming ?? this.upcoming,
    loading: loading ?? this.loading,
    voiceReady: voiceReady ?? this.voiceReady,
    error: error != null ? error() : this.error,
  );
}

/// Saathi profile, ASHA list and recent visits for the start, Settings and detail screens.
@injectable
class HomeBloc extends Bloc<HomeEvent, HomeState> {
  HomeBloc(this._history, this._profile)
    : super(HomeState(ashaId: _profile.ashaId)) {
    on<HomeRefreshRequested>((_, emit) => _load(emit));
    on<HomeProfileChosen>((e, emit) async {
      await _profile.setAshaId(e.ashaId);
      emit(
        state.copyWith(ashaId: e.ashaId, visits: const [], upcoming: const []),
      );
      await _load(emit);
    });
  }

  final VisitHistoryRepository _history;
  final ProfileRepository _profile;

  Future<void> _load(Emitter<HomeState> emit) async {
    emit(state.copyWith(loading: true, error: () => null));
    (await _history.voiceReady()).fold(
      (_) => emit(state.copyWith(voiceReady: false)),
      (ready) => emit(state.copyWith(voiceReady: ready)),
    );
    final ashas = await _history.ashas();
    ashas.fold(
      (f) => emit(state.copyWith(loading: false, error: () => f.message)),
      (list) => emit(state.copyWith(ashas: list)),
    );
    // First launch (or a remembered profile that no longer exists): pick the first Saathi so
    // "Start visit" works straight away. Settings can switch it; the choice is remembered.
    if (state.profile == null && state.ashas.isNotEmpty) {
      final first = state.ashas.first.id;
      await _profile.setAshaId(first);
      emit(state.copyWith(ashaId: first));
    }
    final id = state.ashaId;
    if (id == null || state.profile == null) {
      emit(
        state.copyWith(loading: false, visits: const [], upcoming: const []),
      );
      return;
    }
    final (visits, upcoming) = await (
      _history.recentVisits(id),
      _history.upcomingVisits(id),
    ).wait;
    final failed = [
      visits,
      upcoming,
    ].map((r) => r.fold((f) => f.message, (_) => null));
    emit(
      state.copyWith(
        loading: false,
        visits: visits.fold((_) => null, (l) => l),
        upcoming: upcoming.fold((_) => null, (l) => l),
        error: () => failed.nonNulls.firstOrNull,
      ),
    );
  }
}
