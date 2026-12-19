import 'package:flutter/foundation.dart';

import '../repositories/terfin_repository.dart';
import '../services/terfin/terfin_api_models.dart';

enum TerfinBrowseFilter { all, available, requested }

/// The six states TMDB files a series under, sent to terfin pipe joined the
/// way its own filter panel does.
enum TerfinTvStatus {
  returningSeries(0, 'Returning'),
  planned(1, 'Planned'),
  inProduction(2, 'In Production'),
  ended(3, 'Ended'),
  canceled(4, 'Canceled'),
  pilot(5, 'Pilot');

  const TerfinTvStatus(this.apiValue, this.displayName);

  final int apiValue;
  final String displayName;
}

/// Score floor choices standing in for terfin's rating slider, since a slider
/// is no good to a remote.
enum TerfinMinRating {
  any(null),
  five(5),
  six(6),
  seven(7),
  eight(8),
  nine(9);

  const TerfinMinRating(this.value);

  final int? value;

  String get displayName => this == any ? 'Any' : '$value+';
}

/// Vote count floors, standing in for terfin's vote count slider.
enum TerfinMinVotes {
  any(null),
  fifty(50),
  oneHundred(100),
  twoFifty(250),
  fiveHundred(500),
  oneThousand(1000);

  const TerfinMinVotes(this.value);

  final int? value;

  String get displayName => this == any ? 'Any' : '$value+';
}

/// Runtime windows standing in for terfin's runtime slider, in minutes.
enum TerfinRuntimeFilter {
  any(null, null, 'Any'),
  underHalfHour(null, 30, 'Under 30m'),
  halfToFullHour(30, 60, '30m to 1h'),
  oneToTwoHours(60, 120, '1h to 2h'),
  overTwoHours(120, null, 'Over 2h');

  const TerfinRuntimeFilter(this.gte, this.lte, this.displayName);

  final int? gte;
  final int? lte;
  final String displayName;
}

/// Release windows standing in for terfin's date pickers. Each maps to the
/// first day of its first year through the last day of its last year.
enum TerfinReleaseWindow {
  any(null, null, 'Any'),
  twenties(2020, null, '2020s'),
  tens(2010, 2019, '2010s'),
  aughts(2000, 2009, '2000s'),
  nineties(1990, 1999, '1990s'),
  eighties(1980, 1989, '1980s'),
  older(null, 1979, 'Before 1980');

  const TerfinReleaseWindow(this.fromYear, this.toYear, this.displayName);

  final int? fromYear;
  final int? toYear;
  final String displayName;

  String? get dateGte => fromYear == null ? null : '$fromYear-01-01';
  String? get dateLte => toYear == null ? null : '$toYear-12-31';
}

class TerfinSortOption {
  final String label;
  final String value;
  const TerfinSortOption(this.label, this.value);
}

List<TerfinSortOption> getSortOptionsFor(String mediaType) {
  if (mediaType == 'tv') {
    return const [
      TerfinSortOption('Popularity', 'popularity.desc'),
      TerfinSortOption('Rating', 'vote_average.desc'),
      TerfinSortOption('Release Date', 'first_air_date.desc'),
      TerfinSortOption('Title', 'name.asc'),
    ];
  }
  return const [
    TerfinSortOption('Popularity', 'popularity.desc'),
    TerfinSortOption('Rating', 'vote_average.desc'),
    TerfinSortOption('Release Date', 'primary_release_date.desc'),
    TerfinSortOption('Title', 'original_title.asc'),
    TerfinSortOption('Revenue', 'revenue.desc'),
  ];
}

class TerfinBrowseState {
  final bool isLoading;
  final bool isLoadingMore;
  final Object? error;
  final List<TerfinDiscoverItem> items;
  final int currentPage;
  final int totalPages;
  final TerfinSortOption sortBy;
  final TerfinBrowseFilter filter;
  final String letterFilter;
  final Set<int> genreIds;
  final Set<TerfinTvStatus> tvStatuses;
  final String languageCode;
  final TerfinMinRating minRating;
  final TerfinMinVotes minVotes;
  final TerfinRuntimeFilter runtime;
  final TerfinReleaseWindow released;

  const TerfinBrowseState({
    this.isLoading = false,
    this.isLoadingMore = false,
    this.error,
    this.items = const [],
    this.currentPage = 0,
    this.totalPages = 1,
    this.sortBy = const TerfinSortOption('Popularity', 'popularity.desc'),
    this.filter = TerfinBrowseFilter.all,
    this.letterFilter = '',
    this.genreIds = const {},
    this.tvStatuses = const {},
    this.languageCode = '',
    this.minRating = TerfinMinRating.any,
    this.minVotes = TerfinMinVotes.any,
    this.runtime = TerfinRuntimeFilter.any,
    this.released = TerfinReleaseWindow.any,
  });

  bool get canLoadMore => currentPage < totalPages && !isLoadingMore;

  bool get hasDiscoverFilters =>
      genreIds.isNotEmpty ||
      tvStatuses.isNotEmpty ||
      languageCode.isNotEmpty ||
      minRating != TerfinMinRating.any ||
      minVotes != TerfinMinVotes.any ||
      runtime != TerfinRuntimeFilter.any ||
      released != TerfinReleaseWindow.any;

  TerfinBrowseState copyWith({
    bool? isLoading,
    bool? isLoadingMore,
    Object? error,
    List<TerfinDiscoverItem>? items,
    int? currentPage,
    int? totalPages,
    TerfinSortOption? sortBy,
    TerfinBrowseFilter? filter,
    String? letterFilter,
    Set<int>? genreIds,
    Set<TerfinTvStatus>? tvStatuses,
    String? languageCode,
    TerfinMinRating? minRating,
    TerfinMinVotes? minVotes,
    TerfinRuntimeFilter? runtime,
    TerfinReleaseWindow? released,
  }) =>
      TerfinBrowseState(
        isLoading: isLoading ?? this.isLoading,
        isLoadingMore: isLoadingMore ?? this.isLoadingMore,
        error: error,
        items: items ?? this.items,
        currentPage: currentPage ?? this.currentPage,
        totalPages: totalPages ?? this.totalPages,
        sortBy: sortBy ?? this.sortBy,
        filter: filter ?? this.filter,
        letterFilter: letterFilter ?? this.letterFilter,
        genreIds: genreIds ?? this.genreIds,
        tvStatuses: tvStatuses ?? this.tvStatuses,
        languageCode: languageCode ?? this.languageCode,
        minRating: minRating ?? this.minRating,
        minVotes: minVotes ?? this.minVotes,
        runtime: runtime ?? this.runtime,
        released: released ?? this.released,
      );
}

class TerfinBrowseViewModel extends ChangeNotifier {
  /// How many filtered items a load aims for before it stops reading ahead.
  static const _minMatchesPerLoad = 10;

  /// Ceiling on pages read in one go, so a filter that matches almost nothing
  /// cannot walk the whole library.
  static const _maxPagesPerScan = 6;

  final TerfinRepository _repo;
  final String? filterId;
  final String mediaType;
  final String? filterType;

  bool _requestLookupLoaded = false;
  final Map<int, List<TerfinRequest>> _requestsByMediaId = {};
  final Map<int, List<TerfinRequest>> _requestsByTmdbId = {};

  TerfinBrowseState _state = const TerfinBrowseState();
  TerfinBrowseState get state => _state;

  List<TerfinSortOption> get sortOptions => getSortOptionsFor(mediaType);

  TerfinBrowseViewModel(
    this._repo, {
    this.filterId,
    required this.mediaType,
    this.filterType,
  }) {
    _state = TerfinBrowseState(sortBy: sortOptions.first);
  }

  Future<void> load() async {
    _state = TerfinBrowseState(
      isLoading: true,
      sortBy: _state.sortBy,
      filter: _state.filter,
      letterFilter: _state.letterFilter,
      genreIds: _state.genreIds,
      tvStatuses: _state.tvStatuses,
      languageCode: _state.languageCode,
      minRating: _state.minRating,
      minVotes: _state.minVotes,
      runtime: _state.runtime,
      released: _state.released,
    );
    notifyListeners();

    try {
      await _repo.ensureInitialized();
      await _ensureRequestLookup();
      var pageNum = 1;
      final matches = <TerfinDiscoverItem>[];
      late TerfinDiscoverPage lastPage;

      // A letter or availability filter can reject a whole page, so keep
      // reading ahead until there is enough to fill the grid.
      while (matches.length < _minMatchesPerLoad &&
          pageNum <= _maxPagesPerScan) {
        final page = await _fetchPage(pageNum);
        lastPage = page;
        matches.addAll(_applyFilter(_attachRequesters(page.results)));
        if (page.page >= page.totalPages || page.results.isEmpty) {
          break;
        }
        pageNum++;
      }

      _state = _state.copyWith(
        isLoading: false,
        items: matches,
        currentPage: lastPage.page,
        totalPages: lastPage.totalPages,
      );
    } catch (e) {
      _state = _state.copyWith(isLoading: false, error: e);
    }
    notifyListeners();
  }

  Future<void> loadMore() async {
    if (!_state.canLoadMore) return;

    _state = _state.copyWith(isLoadingMore: true);
    notifyListeners();

    try {
      await _ensureRequestLookup();
      final startPage = _state.currentPage + 1;
      var pageNum = startPage;
      final matches = <TerfinDiscoverItem>[];
      late TerfinDiscoverPage lastPage;

      while (matches.length < _minMatchesPerLoad &&
          pageNum < startPage + _maxPagesPerScan) {
        final page = await _fetchPage(pageNum);
        lastPage = page;
        matches.addAll(_applyFilter(_attachRequesters(page.results)));
        if (page.page >= page.totalPages || page.results.isEmpty) {
          break;
        }
        pageNum++;
      }

      _state = _state.copyWith(
        isLoadingMore: false,
        items: [..._state.items, ...matches],
        currentPage: lastPage.page,
        totalPages: lastPage.totalPages,
      );
    } catch (e) {
      _state = _state.copyWith(isLoadingMore: false);
    }
    notifyListeners();
  }

  void setSortBy(TerfinSortOption option) {
    if (option.value == _state.sortBy.value) return;
    _state = _state.copyWith(sortBy: option);
    load();
  }

  void setFilter(TerfinBrowseFilter filter) {
    if (filter == _state.filter) return;
    _state = _state.copyWith(filter: filter);
    load();
  }

  void setLetterFilter(String letter) {
    if (letter == _state.letterFilter) return;
    _state = _state.copyWith(letterFilter: letter);
    load();
  }

  void toggleGenre(int genreId) {
    final ids = Set<int>.of(_state.genreIds);
    if (!ids.remove(genreId)) ids.add(genreId);
    _state = _state.copyWith(genreIds: ids);
    load();
  }

  void toggleTvStatus(TerfinTvStatus status) {
    final statuses = Set<TerfinTvStatus>.of(_state.tvStatuses);
    if (!statuses.remove(status)) statuses.add(status);
    _state = _state.copyWith(tvStatuses: statuses);
    load();
  }

  void setLanguage(String code) {
    if (code == _state.languageCode) return;
    _state = _state.copyWith(languageCode: code);
    load();
  }

  void setMinRating(TerfinMinRating value) {
    if (value == _state.minRating) return;
    _state = _state.copyWith(minRating: value);
    load();
  }

  void setMinVotes(TerfinMinVotes value) {
    if (value == _state.minVotes) return;
    _state = _state.copyWith(minVotes: value);
    load();
  }

  void setRuntime(TerfinRuntimeFilter value) {
    if (value == _state.runtime) return;
    _state = _state.copyWith(runtime: value);
    load();
  }

  void setReleased(TerfinReleaseWindow value) {
    if (value == _state.released) return;
    _state = _state.copyWith(released: value);
    load();
  }

  void clearDiscoverFilters() {
    if (!_state.hasDiscoverFilters) return;
    _state = _state.copyWith(
      genreIds: const {},
      tvStatuses: const {},
      languageCode: '',
      minRating: TerfinMinRating.any,
      minVotes: TerfinMinVotes.any,
      runtime: TerfinRuntimeFilter.any,
      released: TerfinReleaseWindow.any,
    );
    load();
  }

  /// The genres and languages the filter dialog offers, read once on first
  /// open. Genres come scoped to the media type this browse shows.
  List<TerfinGenre> _filterGenres = const [];
  List<TerfinGenre> get filterGenres => _filterGenres;

  List<TerfinLanguage> _filterLanguages = const [];
  List<TerfinLanguage> get filterLanguages => _filterLanguages;

  bool _filterOptionsRequested = false;

  Future<void> ensureFilterOptionsLoaded() async {
    if (_filterOptionsRequested) return;
    _filterOptionsRequested = true;
    try {
      final (genres, languages) = await (
        mediaType == 'tv'
            ? _repo.getGenreSliderTv()
            : _repo.getGenreSliderMovies(),
        _repo.getLanguages(),
      ).wait;
      languages.sort((a, b) => a.name.compareTo(b.name));
      _filterGenres = genres;
      _filterLanguages = languages;
      notifyListeners();
    } catch (_) {
      // The dialog just shows the static sections when the lists fail.
    }
  }

  Future<TerfinDiscoverPage> _fetchPage(int page) {
    final id = filterId != null ? int.tryParse(filterId!) : null;
    // A genre this browse was opened on and genres picked in the dialog ride
    // the same parameter, comma joined the way terfin's own panel sends them.
    final genreIds = {
      if (filterType == 'genre' && id != null) id,
      ..._state.genreIds,
    };
    final genre = genreIds.isEmpty ? null : genreIds.join(',');
    final language = _state.languageCode.isEmpty ? null : _state.languageCode;
    final voteAverageGte = _state.minRating.value?.toDouble();
    final voteCountGte = _state.minVotes.value;
    final runtime = _state.runtime;
    final released = _state.released;
    if (mediaType == 'tv') {
      return _repo.discoverTv(
        page: page,
        sortBy: _state.sortBy.value,
        genre: genre,
        network: filterType == 'network' ? id : null,
        keywords: filterType == 'keyword' ? id : null,
        language: language,
        status: _state.tvStatuses.isEmpty
            ? null
            : _state.tvStatuses.map((s) => s.apiValue).join('|'),
        voteAverageGte: voteAverageGte,
        voteCountGte: voteCountGte,
        withRuntimeGte: runtime.gte,
        withRuntimeLte: runtime.lte,
        firstAirDateGte: released.dateGte,
        firstAirDateLte: released.dateLte,
      );
    }
    return _repo.discoverMovies(
      page: page,
      sortBy: _state.sortBy.value,
      genre: genre,
      studio: filterType == 'studio' ? id : null,
      keywords: filterType == 'keyword' ? id : null,
      language: language,
      voteAverageGte: voteAverageGte,
      voteCountGte: voteCountGte,
      withRuntimeGte: runtime.gte,
      withRuntimeLte: runtime.lte,
      primaryReleaseDateGte: released.dateGte,
      primaryReleaseDateLte: released.dateLte,
    );
  }

  Future<void> _ensureRequestLookup() async {
    if (_requestLookupLoaded) return;
    try {
      final user = await _repo.getCurrentUser();
      const pageSize = 200;
      const maxItems = 1000;
      var offset = 0;

      while (offset < maxItems) {
        final response = await _repo.getRequests(
          requestedBy: user.canViewAllRequests ? null : user.id,
          limit: pageSize,
          offset: offset,
        );

        for (final req in response.results) {
          if (req.status != TerfinRequest.statusPending &&
              req.status != TerfinRequest.statusApproved) {
            continue;
          }

          final media = req.media;
          if (media == null) continue;

          _requestsByMediaId.putIfAbsent(media.id, () => []).add(req);
          final tmdbId = media.tmdbId;
          if (tmdbId != null) {
            _requestsByTmdbId.putIfAbsent(tmdbId, () => []).add(req);
          }
        }

        if (response.results.length < pageSize) {
          break;
        }

        offset += pageSize;
      }
    } catch (_) {
    } finally {
      _requestLookupLoaded = true;
    }
  }

  List<TerfinDiscoverItem> _attachRequesters(List<TerfinDiscoverItem> items) {
    if (_requestsByMediaId.isEmpty && _requestsByTmdbId.isEmpty) {
      return items;
    }

    return items.map((item) {
      final status = item.mediaInfo?.status;
      if (status != 2 && status != 3) {
        return item;
      }

      final mediaInfo = item.mediaInfo;
      if (mediaInfo == null || (mediaInfo.requests?.isNotEmpty ?? false)) {
        return item;
      }

      final byMediaId = mediaInfo.id != null ? _requestsByMediaId[mediaInfo.id!] : null;
      final byTmdbId = mediaInfo.tmdbId != null
          ? _requestsByTmdbId[mediaInfo.tmdbId!]
          : _requestsByTmdbId[item.id];
      final requests = byMediaId ?? byTmdbId;

      if (requests == null || requests.isEmpty) {
        return item;
      }

      return TerfinDiscoverItem(
        id: item.id,
        mediaType: item.mediaType,
        title: item.title,
        name: item.name,
        originalTitle: item.originalTitle,
        originalName: item.originalName,
        posterPath: item.posterPath,
        backdropPath: item.backdropPath,
        overview: item.overview,
        releaseDate: item.releaseDate,
        firstAirDate: item.firstAirDate,
        originalLanguage: item.originalLanguage,
        genreIds: item.genreIds,
        voteAverage: item.voteAverage,
        voteCount: item.voteCount,
        popularity: item.popularity,
        adult: item.adult,
        mediaInfo: TerfinMediaInfo(
          id: mediaInfo.id,
          tmdbId: mediaInfo.tmdbId,
          tvdbId: mediaInfo.tvdbId,
          status: mediaInfo.status,
          status4k: mediaInfo.status4k,
          requests: requests,
        ),
        character: item.character,
        job: item.job,
        department: item.department,
      );
    }).toList();
  }

  List<TerfinDiscoverItem> _applyFilter(List<TerfinDiscoverItem> items) {
    final letterFilter = _state.letterFilter;
    return items.where((item) {
      if (item.isBlacklisted) return false;

      final matchesStatus = switch (_state.filter) {
        TerfinBrowseFilter.available =>
          item.mediaInfo?.status == 4 || item.mediaInfo?.status == 5,
        TerfinBrowseFilter.requested =>
          item.mediaInfo?.status == 2 || item.mediaInfo?.status == 3,
        TerfinBrowseFilter.all => true,
      };

      if (!matchesStatus) {
        return false;
      }

      if (letterFilter.isEmpty) {
        return true;
      }

      final title = item.displayTitle.trim();
      if (title.isEmpty) {
        return false;
      }

      final first = title[0].toUpperCase();
      if (letterFilter == '#') {
        return !RegExp(r'[A-Z]').hasMatch(first);
      }

      return first == letterFilter;
    }).toList();
  }
}
