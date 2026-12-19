import 'package:flutter/foundation.dart';

import '../repositories/terfin_repository.dart';
import '../services/terfin/terfin_api_models.dart';

class TerfinPersonState {
  final bool isLoading;
  final Object? error;
  final TerfinPersonDetails? person;
  final List<TerfinDiscoverItem> castCredits;
  final List<TerfinDiscoverItem> crewCredits;

  const TerfinPersonState({
    this.isLoading = false,
    this.error,
    this.person,
    this.castCredits = const [],
    this.crewCredits = const [],
  });
}

class TerfinPersonViewModel extends ChangeNotifier {
  final TerfinRepository _repo;

  TerfinPersonState _state = const TerfinPersonState();
  TerfinPersonState get state => _state;

  TerfinPersonViewModel(this._repo);

  Future<void> load(int personId) async {
    _state = const TerfinPersonState(isLoading: true);
    notifyListeners();

    try {
      await _repo.ensureInitialized();

      final results = await Future.wait([
        _repo.getPersonDetails(personId),
        _repo.getPersonCombinedCredits(personId),
      ]);

      final person = results[0] as TerfinPersonDetails;
      final credits = results[1] as TerfinPersonCombinedCredits;

      final castWithPosters = credits.cast
          .where((i) => i.posterPath != null && !i.isBlacklisted)
          .toList()
        ..sort((a, b) => a.displayTitle.compareTo(b.displayTitle));

      final crewWithPosters = credits.crew
          .where((i) => i.posterPath != null && !i.isBlacklisted)
          .toList()
        ..sort((a, b) => a.displayTitle.compareTo(b.displayTitle));

      _state = TerfinPersonState(
        person: person,
        castCredits: castWithPosters,
        crewCredits: crewWithPosters,
      );
    } catch (e) {
      _state = TerfinPersonState(error: e);
    }
    notifyListeners();
  }
}
