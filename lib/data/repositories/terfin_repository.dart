import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:server_core/server_core.dart';

import '../../auth/repositories/session_repository.dart';
import '../../auth/services/silo_token_storage.dart';
import '../services/terfin/terfin_api_models.dart';
import '../services/terfin/terfin_discover_sliders.dart';
import '../services/terfin/terfin_http_client.dart';
import '../services/terfin/terfin_models.dart';
import '../services/terfin/silo_terfin_http_client.dart';

class TerfinRepository {
  final PreferenceStore _store;
  final SessionRepository _session;
  final MediaServerClient _client;

  TerfinHttpClient? _httpClient;
  bool _initialized = false;
  String? _lastUserId;

  // Serializes init so two callers cant tear down each other's HTTP client at
  // once. A forced discover reload racing the nav badge used to close the
  // client mid probe, so the discover screen saw a dropped request and showed
  // Terfin as logged out.
  Future<void> _initChain = Future<void>.value();

  bool _isAvailable = false;
  bool _isMoonfinMode = false;
  bool _serverReportsEnabled = false;
  Map<String, dynamic>? _cachedPublicSettings;

  // Blocks further silent Quick Connect attempts after the server says it
  // can't support them. Kept in memory only so an upgrade or restart retries
  // instead of staying blocked forever.
  bool _quickConnectSsoBlocked = false;

  int _lastSessionCheckMs = 0;
  int _lastInitAttemptMs = 0;
  bool _lastSessionValid = false;
  static const _sessionCacheDurationMs = 5 * 60 * 1000;

  int _lastBadgeCountMs = 0;
  int _cachedBadgeCount = 0;
  static const _badgeCountCacheDurationMs = 60 * 1000;

  final Map<String, TerfinMediaSummary> _mediaSummaryCache = {};

  // Every slider row on Home asks for the list while it loads, so they share
  // one read. Admins rarely touch it, and the Home settings screen forces a
  // fresh one to pick up new sliders.
  Future<List<TerfinDiscoverSlider>>? _discoverSliders;
  int _discoverSlidersAtMs = 0;
  static const _discoverSlidersCacheDurationMs = 5 * 60 * 1000;

  bool get isAvailable => _isAvailable;
  bool get isMoonfinMode => _isMoonfinMode;

  /// Whether the server has Terfin configured and enabled, regardless of whether
  /// this user has a session yet. Lets callers tell "not set up on the server"
  /// apart from "set up but not signed in".
  bool get serverReportsEnabled => _serverReportsEnabled;

  TerfinRepository(this._store, this._session, this._client);

  String _userKey(String key) {
    final uid = _session.activeUserId ?? '';
    return 'seerr_${key}_$uid';
  }

  String get _enabledKey => _userKey('enabled');
  String get _authMethodKey => _userKey('auth_method');
  String get _moonfinModeKey => _userKey('moonfin_mode');
  String get _moonfinDisplayNameKey => _userKey('moonfin_display_name');
  String get _moonfinUserIdKey => _userKey('moonfin_user_id');
  String get _lastConnectionSuccessKey => _userKey('last_connection_success');

  void _invalidateSessionCache() {
    _lastSessionCheckMs = 0;
    _lastSessionValid = false;
  }

  Future<void> ensureInitialized({bool force = false}) {
    final next = _initChain.then((_) => _ensureInitialized(force: force));
    _initChain = next.catchError((_) {});
    return next;
  }

  Future<void> _ensureInitialized({bool force = false}) async {
    final currentUserId = _session.activeUserId;

    if (force) {
      _initialized = false;
      _httpClient?.close();
      _httpClient = null;
      _isAvailable = false;
      _invalidateSessionCache();
    }

    if (_initialized && currentUserId != null && currentUserId != _lastUserId) {
      _initialized = false;
      _httpClient?.close();
      _httpClient = null;
      _isAvailable = false;
      _invalidateSessionCache();
    }

    if (_initialized && _httpClient == null) {
      _initialized = false;
    }

    final now = DateTime.now().millisecondsSinceEpoch;
    if (_initialized && !_isAvailable) {
      if (now - _lastInitAttemptMs > 30000) {
        _initialized = false;
        _httpClient?.close();
        _httpClient = null;
      }
    }

    if (_initialized) return;
    if (_httpClient != null && _isAvailable) {
      _initialized = true;
      return;
    }
    _lastInitAttemptMs = now;

    try {
      if (currentUserId == null) {
        _isAvailable = false;
        _serverReportsEnabled = false;
        _initialized = true;
        return;
      }

      _lastUserId = currentUserId;

      await _initMoonfinMode();
      _initialized = true;
    } catch (_) {
      _isAvailable = false;
      _initialized = true;
    }
  }

  Future<void> _initMoonfinMode() async {
    // Silo has requests of its own, and its session is the requests session.
    final silo = siloClientOf(_client);
    if (silo != null) {
      _httpClient?.close();
      _httpClient = SiloTerfinHttpClient(silo);
      _cachedPublicSettings = null;
      _discoverSliders = null;
      _isMoonfinMode = true;
      try {
        final status = await _httpClient!.getMoonfinStatus();
        _isAvailable = status.authenticated;
        _serverReportsEnabled = status.enabled;
      } catch (_) {
        _isAvailable = false;
        _serverReportsEnabled = false;
      }
      return;
    }

    final baseUrl = _client.baseUrl;
    final token = _client.accessToken;
    if (baseUrl.isEmpty || token == null || token.isEmpty) {
      _isAvailable = false;
      return;
    }

    _initClient(MoonfinProxyConfig(
      jellyfinBaseUrl: baseUrl,
      jellyfinToken: token,
    ));
    _isMoonfinMode = true;

    try {
      final status = await _httpClient!.getMoonfinStatus();
      _isAvailable = status.authenticated;
      _serverReportsEnabled = status.enabled;
    } catch (_) {
      _isAvailable = false;
      _serverReportsEnabled = false;
    }
  }

  void _initClient(MoonfinProxyConfig proxyConfig) {
    _httpClient?.close();
    _httpClient = TerfinHttpClient(proxyConfig: proxyConfig);
    _cachedPublicSettings = null;
    _discoverSliders = null;
  }

  Future<T> _withClient<T>(
    Future<T> Function(TerfinHttpClient client) fn,
  ) async {
    await ensureInitialized();
    final client = _httpClient;
    if (client == null) throw StateError('Terfin HTTP client not initialized');
    return fn(client);
  }

  Future<bool> testConnection() => _withClient((c) => c.testConnection());

  Future<bool> isSessionValid() async {
    try {
      await _withClient((c) => c.getCurrentUser());
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> isSessionValidCached() async {
    final now = DateTime.now().millisecondsSinceEpoch;
    if ((now - _lastSessionCheckMs) < _sessionCacheDurationMs &&
        _lastSessionValid) {
      return true;
    }
    final valid = await isSessionValid();
    _lastSessionCheckMs = DateTime.now().millisecondsSinceEpoch;
    _lastSessionValid = valid;
    return valid;
  }

  Future<TerfinUser> getCurrentUser() =>
      _withClient((c) async => TerfinUser.fromJson(await c.getCurrentUser()));

  Future<MoonfinStatusResponse> configureWithMoonfin({
    required String jellyfinBaseUrl,
    required String jellyfinToken,
  }) async {
    final userId = _session.activeUserId;
    if (userId == null) throw StateError('No active user');
    _lastUserId = userId;

    _initClient(MoonfinProxyConfig(
      jellyfinBaseUrl: jellyfinBaseUrl,
      jellyfinToken: jellyfinToken,
    ));

    final status = await _httpClient!.getMoonfinStatus();
    final effectiveEnabled = status.enabled && status.authenticated;
    _serverReportsEnabled = status.enabled;

    await _store.setBool(_moonfinModeKey, true);
    if (effectiveEnabled) {
      await _store.setBool(_enabledKey, true);
    } else if (!status.enabled) {
      await _store.setBool(_enabledKey, false);
    }
    await _store.setString(_authMethodKey, 'moonfin');
    _isMoonfinMode = true;

    if (effectiveEnabled) {
      if (status.seerrUserId != null) {
        await _store.setString(
          _moonfinUserIdKey,
          status.seerrUserId.toString(),
        );
      }
      _isAvailable = true;
    } else {
      _isAvailable = false;
    }

    return status;
  }

  Future<MoonfinStatusResponse> checkMoonfinStatus() =>
      _withClient((c) => c.getMoonfinStatus());

  Future<void> bootstrapMoonfinSso({
    required String jellyfinBaseUrl,
    required String jellyfinToken,
    String? username,
    String? password,
  }) async {
    final status = await configureWithMoonfin(
      jellyfinBaseUrl: jellyfinBaseUrl,
      jellyfinToken: jellyfinToken,
    );

    if (status.authenticated) return;
    if (!status.enabled) return;

    final hasPassword = username != null &&
        username.isNotEmpty &&
        password != null &&
        password.isNotEmpty;

    // Quick Connect and restored-token logins never held a password, so they
    // sign in through the plugin's Quick Connect bridge instead.
    if (!hasPassword) {
      await tryQuickConnectSignIn(username: username);
      return;
    }

    // Try to establish the session on each login. The caller retries this a few
    // times across a startup window, so a server that is briefly unreachable
    // recovers on its own instead of staying logged out until the next login.
    try {
      await loginWithMoonbase(username: username, password: password);
    } catch (_) {}
  }

  /// Attempts the password-less Quick Connect sign in through the plugin.
  /// Returns true when a session was minted. Failures never throw: the server
  /// saying it can't support the flow blocks further attempts this run, and
  /// anything else, including an old plugin answering with a generic error, is
  /// treated as transient so the startup retries can recover from it.
  Future<bool> tryQuickConnectSignIn({String? username}) async {
    if (_quickConnectSsoBlocked) return false;
    final client = _httpClient;
    if (client == null) return false;

    try {
      final result = await client.moonfinQuickConnectLogin(username: username);
      if (result.success) {
        await _store.setString(
          _moonfinDisplayNameKey,
          result.displayName ?? '',
        );
        await _store.setString(
          _moonfinUserIdKey,
          result.seerrUserId?.toString() ?? '',
        );
        await _store.setString(_authMethodKey, 'moonfin');
        await _store.setBool(_enabledKey, true);
        await _store.setBool(_lastConnectionSuccessKey, true);
        _isMoonfinMode = true;
        _isAvailable = true;
        _serverReportsEnabled = true;
        _invalidateSessionCache();
        return true;
      }

      if (result.errorCode == 'sso_unsupported' ||
          result.errorCode == 'quickconnect_disabled') {
        _quickConnectSsoBlocked = true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<MoonfinLoginResponse> loginWithMoonbase({
    required String username,
    required String password,
    String authType = 'jellyfin',
  }) async {
    await ensureInitialized();
    if (_httpClient == null) {
      await _initMoonfinMode();
    }
    final client = _httpClient;
    if (client == null) {
      throw StateError(
        'Moonfin plugin proxy unavailable (no active Jellyfin session)',
      );
    }

    final response = await client.moonfinLogin(
      username: username,
      password: password,
      authType: authType,
    );

    await _store.setString(
      _moonfinDisplayNameKey,
      response.displayName ?? '',
    );
    await _store.setString(
      _moonfinUserIdKey,
      response.seerrUserId?.toString() ?? '',
    );
    await _store.setString(_authMethodKey, 'moonfin');
    await _store.setBool(_enabledKey, true);
    await _store.setBool(_lastConnectionSuccessKey, true);
    _isMoonfinMode = true;
    _isAvailable = true;
    _serverReportsEnabled = true;
    _invalidateSessionCache();

    return response;
  }

  Future<void> logoutMoonfin() async {
    final client = _httpClient;
    if (client != null) {
      try {
        await client.moonfinLogout();
      } catch (_) {}
    }

    await _store.setString(_moonfinDisplayNameKey, '');
    await _store.setString(_moonfinUserIdKey, '');
    await _store.setBool(_enabledKey, false);
    await _store.setString(_authMethodKey, 'moonfin');
    await _store.setBool(_moonfinModeKey, true);

    _isMoonfinMode = true;
    _isAvailable = false;
    _invalidateSessionCache();
  }

  Future<TerfinDiscoverPage> getTrending({int limit = 20, int offset = 0}) =>
      _withClient(
        (c) async => TerfinDiscoverPage.fromJson(
          await c.getTrending(limit: limit, offset: offset),
        ),
      );

  Future<TerfinDiscoverPage> getTrendingMovies({
    int limit = 20,
    int offset = 0,
  }) => _withClient(
    (c) async => TerfinDiscoverPage.fromJson(
      await c.getTrendingMovies(limit: limit, offset: offset),
    ),
  );

  Future<TerfinDiscoverPage> getTrendingTv({int limit = 20, int offset = 0}) =>
      _withClient(
        (c) async => TerfinDiscoverPage.fromJson(
          await c.getTrendingTv(limit: limit, offset: offset),
        ),
      );

  Future<TerfinDiscoverPage> getTopMovies({int limit = 20, int offset = 0}) =>
      _withClient(
        (c) async => TerfinDiscoverPage.fromJson(
          await c.getTopMovies(limit: limit, offset: offset),
        ),
      );

  Future<TerfinDiscoverPage> getTopTv({int limit = 20, int offset = 0}) =>
      _withClient(
        (c) async => TerfinDiscoverPage.fromJson(
          await c.getTopTv(limit: limit, offset: offset),
        ),
      );

  Future<TerfinDiscoverPage> getUpcomingMovies({int page = 1}) => _withClient(
    (c) async =>
        TerfinDiscoverPage.fromJson(await c.getUpcomingMovies(page: page)),
  );

  Future<TerfinDiscoverPage> getUpcomingTv({int page = 1}) => _withClient(
    (c) async => TerfinDiscoverPage.fromJson(await c.getUpcomingTv(page: page)),
  );

  Future<TerfinDiscoverPage> getWatchlist({int page = 1}) => _withClient(
    (c) async => TerfinDiscoverPage.fromJson(await c.getWatchlist(page: page)),
  );

  Future<void> addToWatchlist({required int tmdbId, required String mediaType}) =>
      _withClient((c) => c.addToWatchlist(tmdbId: tmdbId, mediaType: mediaType));

  Future<void> removeFromWatchlist({required int tmdbId, required String mediaType}) =>
      _withClient((c) => c.removeFromWatchlist(tmdbId: tmdbId, mediaType: mediaType));

  Future<TerfinDiscoverPage> discoverMovies({
    int page = 1,
    String sortBy = 'popularity.desc',
    String? genre,
    int? studio,
    int? keywords,
    String? language,
    double? voteAverageGte,
    int? voteCountGte,
    int? withRuntimeGte,
    int? withRuntimeLte,
    String? primaryReleaseDateGte,
    String? primaryReleaseDateLte,
  }) => _withClient(
    (c) async => TerfinDiscoverPage.fromJson(
      await c.discoverMovies(
        page: page,
        sortBy: sortBy,
        genre: genre,
        studio: studio,
        keywords: keywords,
        language: language,
        voteAverageGte: voteAverageGte,
        voteCountGte: voteCountGte,
        withRuntimeGte: withRuntimeGte,
        withRuntimeLte: withRuntimeLte,
        primaryReleaseDateGte: primaryReleaseDateGte,
        primaryReleaseDateLte: primaryReleaseDateLte,
      ),
    ),
  );

  Future<TerfinDiscoverPage> discoverTv({
    int page = 1,
    String sortBy = 'popularity.desc',
    String? genre,
    int? network,
    int? keywords,
    String? language,
    String? status,
    double? voteAverageGte,
    int? voteCountGte,
    int? withRuntimeGte,
    int? withRuntimeLte,
    String? firstAirDateGte,
    String? firstAirDateLte,
  }) => _withClient(
    (c) async => TerfinDiscoverPage.fromJson(
      await c.discoverTv(
        page: page,
        sortBy: sortBy,
        genre: genre,
        network: network,
        keywords: keywords,
        language: language,
        status: status,
        voteAverageGte: voteAverageGte,
        voteCountGte: voteCountGte,
        withRuntimeGte: withRuntimeGte,
        withRuntimeLte: withRuntimeLte,
        firstAirDateGte: firstAirDateGte,
        firstAirDateLte: firstAirDateLte,
      ),
    ),
  );

  /// The sliders on Terfin's discover page. A failed read isn't kept, so the
  /// next caller tries again.
  Future<List<TerfinDiscoverSlider>> getDiscoverSliders({bool force = false}) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final cached = _discoverSliders;
    if (!force &&
        cached != null &&
        now - _discoverSlidersAtMs < _discoverSlidersCacheDurationMs) {
      return cached;
    }
    final fresh = _withClient(
      (c) async => (await c.getDiscoverSliders())
          .map(TerfinDiscoverSlider.tryFromJson)
          .whereType<TerfinDiscoverSlider>()
          .toList(growable: false),
    );
    _discoverSliders = fresh;
    _discoverSlidersAtMs = now;
    fresh.catchError((Object _) {
      if (identical(_discoverSliders, fresh)) _discoverSliders = null;
      return const <TerfinDiscoverSlider>[];
    });
    return fresh;
  }

  /// One page of [slider]'s results. A search slider also finds people, which
  /// have no page to open, so only movies and series are kept.
  Future<TerfinDiscoverPage> getSliderPage(
    TerfinDiscoverSlider slider, {
    int page = 1,
  }) async {
    final query = slider.query;
    if (query == null) return const TerfinDiscoverPage();
    final result = await _withClient(
      (c) async => TerfinDiscoverPage.fromJson(
        await c.getSliderPage(query.path, query.params, page: page),
      ),
    );
    return TerfinDiscoverPage(
      results: result.results
          .where((item) => item.mediaType == 'movie' || item.mediaType == 'tv')
          .toList(growable: false),
      totalPages: result.totalPages,
      totalResults: result.totalResults,
      page: result.page,
    );
  }

  Future<List<TerfinLanguage>> getLanguages() => _withClient(
    (c) async => (await c.getLanguages())
        .whereType<Map>()
        .map((e) => TerfinLanguage.fromJson(e.cast<String, dynamic>()))
        .where((l) => l.code.isNotEmpty)
        .toList(),
  );

  Future<TerfinDiscoverPage> search(
    String query, {
    String? mediaType,
    int limit = 20,
    int offset = 0,
  }) => _withClient(
    (c) async => TerfinDiscoverPage.fromJson(
      await c.search(query, mediaType: mediaType, limit: limit, offset: offset),
    ),
  );

  Future<TerfinMovieDetails> getMovieDetails(int tmdbId) => _withClient(
    (c) async => TerfinMovieDetails.fromJson(await c.getMovieDetails(tmdbId)),
  );

  Future<TerfinTvDetails> getTvDetails(int tmdbId) => _withClient(
    (c) async => TerfinTvDetails.fromJson(await c.getTvDetails(tmdbId)),
  );

  Future<TerfinTvDetails> getTvDetailsByTvdb(int tvdbId) => _withClient(
    (c) async => TerfinTvDetails.fromJson(await c.getTvDetailsByTvdb(tvdbId)),
  );

  Future<(TerfinMovieDetails, bool)> getMovieDetailsWithWatchlist(int tmdbId) =>
      _withClient((c) async {
        final json = await c.getMovieDetails(tmdbId);
        return (
          TerfinMovieDetails.fromJson(json),
          json['onUserWatchlist'] as bool? ?? false,
        );
      });

  Future<(TerfinTvDetails, bool)> getTvDetailsWithWatchlist(int tmdbId) =>
      _withClient((c) async {
        final json = await c.getTvDetails(tmdbId);
        return (
          TerfinTvDetails.fromJson(json),
          json['onUserWatchlist'] as bool? ?? false,
        );
      });

  Future<TerfinDiscoverPage> getSimilarMovies(int tmdbId, {int page = 1}) =>
      _withClient(
        (c) async => TerfinDiscoverPage.fromJson(
          await c.getSimilarMovies(tmdbId, page: page),
        ),
      );

  Future<TerfinDiscoverPage> getSimilarTv(int tmdbId, {int page = 1}) =>
      _withClient(
        (c) async => TerfinDiscoverPage.fromJson(
          await c.getSimilarTv(tmdbId, page: page),
        ),
      );

  Future<TerfinDiscoverPage> getMovieRecommendations(
    int tmdbId, {
    int page = 1,
  }) => _withClient(
    (c) async => TerfinDiscoverPage.fromJson(
      await c.getMovieRecommendations(tmdbId, page: page),
    ),
  );

  Future<TerfinDiscoverPage> getTvRecommendations(int tmdbId, {int page = 1}) =>
      _withClient(
        (c) async => TerfinDiscoverPage.fromJson(
          await c.getTvRecommendations(tmdbId, page: page),
        ),
      );

  Future<TerfinPersonDetails> getPersonDetails(int personId) => _withClient(
    (c) async =>
        TerfinPersonDetails.fromJson(await c.getPersonDetails(personId)),
  );

  Future<TerfinPersonCombinedCredits> getPersonCombinedCredits(int personId) =>
      _withClient(
        (c) async => TerfinPersonCombinedCredits.fromJson(
          await c.getPersonCombinedCredits(personId),
        ),
      );

  Future<List<TerfinGenre>> getGenreSliderMovies() => _withClient(
    (c) async => (await c.getGenreSliderMovies())
        .cast<Map<String, dynamic>>()
        .map(TerfinGenre.fromJson)
        .toList(),
  );

  Future<List<TerfinGenre>> getGenreSliderTv() => _withClient(
    (c) async => (await c.getGenreSliderTv())
        .cast<Map<String, dynamic>>()
        .map(TerfinGenre.fromJson)
        .toList(),
  );

  Future<TerfinRequestListResponse> getRequests({
    String? filter,
    String? sort,
    int? requestedBy,
    int limit = 50,
    int offset = 0,
  }) => _withClient(
    (c) async => TerfinRequestListResponse.fromJson(
      await c.getRequests(
        filter: filter,
        sort: sort,
        requestedBy: requestedBy,
        limit: limit,
        offset: offset,
      ),
    ),
  );

  Future<TerfinRequest> getRequest(int requestId) => _withClient(
    (c) async => TerfinRequest.fromJson(await c.getRequest(requestId)),
  );

  Future<TerfinRequest> createRequest({
    required int mediaId,
    required String mediaType,
    List<int>? seasons,
    bool allSeasons = false,
    bool is4k = false,
    int? profileId,
    String? rootFolder,
    int? serverId,
  }) => _withClient(
    (c) async => TerfinRequest.fromJson(
      await c.createRequest(
        mediaId: mediaId,
        mediaType: mediaType,
        seasons: seasons,
        allSeasons: allSeasons,
        is4k: is4k,
        profileId: profileId,
        rootFolder: rootFolder,
        serverId: serverId,
      ),
    ),
  );

  Future<void> deleteRequest(int requestId) =>
      _withClient((c) => c.deleteRequest(requestId));

  Future<List<TerfinMedia>> getRecentlyAdded({int limit = 20}) =>
      _withClient((c) async {
        final data = await c.getRecentlyAdded(take: limit);
        final results =
            (data['results'] as List?)?.cast<Map<String, dynamic>>() ?? [];
        return results.map(TerfinMedia.fromJson).toList();
      });

  Future<void> approveRequest(int requestId) =>
      _withClient((c) => c.approveRequest(requestId));

  Future<void> declineRequest(int requestId) =>
      _withClient((c) => c.declineRequest(requestId));

  Future<void> retryRequest(int requestId) =>
      _withClient((c) => c.retryRequest(requestId));

  Future<TerfinRequestCounts> getRequestCount() => _withClient(
    (c) async => TerfinRequestCounts.fromJson(await c.getRequestCount()),
  );

  /// Pending requests plus open issues, for the discover entry badge.
  /// Cached briefly and only counted for users who can act on them.
  Future<int> getActionableBadgeCount({bool force = false}) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (!force && (now - _lastBadgeCountMs) < _badgeCountCacheDurationMs) {
      return _cachedBadgeCount;
    }

    var count = 0;
    try {
      final user = await getCurrentUser();
      if (user.hasPermission(TerfinPermission.manageRequests)) {
        try {
          count += (await getRequestCount()).pending;
        } catch (_) {}
      }
      if (user.canManageIssues) {
        try {
          count += (await getIssueCount()).open;
        } catch (_) {}
      }
    } catch (_) {}

    _cachedBadgeCount = count;
    _lastBadgeCountMs = DateTime.now().millisecondsSinceEpoch;
    return count;
  }

  void invalidateBadgeCount() {
    _lastBadgeCountMs = 0;
  }

  /// Title and poster for a card, since the request and issue lists only
  /// carry media ids. Cached for the session.
  Future<TerfinMediaSummary?> getMediaSummary(
    int tmdbId,
    String mediaType,
  ) async {
    final key = '$mediaType:$tmdbId';
    final cached = _mediaSummaryCache[key];
    if (cached != null) return cached;

    try {
      final TerfinMediaSummary summary;
      if (mediaType == 'tv') {
        final details = await getTvDetails(tmdbId);
        summary = TerfinMediaSummary(
          title: details.displayTitle,
          posterPath: details.posterPath,
        );
      } else {
        final details = await getMovieDetails(tmdbId);
        summary = TerfinMediaSummary(
          title: details.title,
          posterPath: details.posterPath,
        );
      }
      _mediaSummaryCache[key] = summary;
      return summary;
    } catch (_) {
      return null;
    }
  }

  Future<TerfinQuota> getUserQuota(int userId) => _withClient(
    (c) async => TerfinQuota.fromJson(await c.getUserQuota(userId)),
  );

  Future<TerfinCollection> getCollectionDetails(int collectionId) => _withClient(
    (c) async => TerfinCollection.fromJson(
      await c.getCollectionDetails(collectionId),
    ),
  );

  Future<TerfinIssue> createIssue({
    required int issueType,
    required String message,
    required int mediaId,
    int problemSeason = 0,
    int problemEpisode = 0,
  }) => _withClient(
    (c) async => TerfinIssue.fromJson(
      await c.createIssue(
        issueType: issueType,
        message: message,
        mediaId: mediaId,
        problemSeason: problemSeason,
        problemEpisode: problemEpisode,
      ),
    ),
  );

  Future<TerfinIssueListResponse> getIssues({
    String? filter,
    String? sort,
    int limit = 20,
    int offset = 0,
  }) => _withClient(
    (c) async => TerfinIssueListResponse.fromJson(
      await c.getIssues(
        filter: filter,
        sort: sort,
        limit: limit,
        offset: offset,
      ),
    ),
  );

  Future<TerfinIssueCounts> getIssueCount() => _withClient(
    (c) async => TerfinIssueCounts.fromJson(await c.getIssueCount()),
  );

  Future<TerfinIssue> getIssue(int issueId) => _withClient(
    (c) async => TerfinIssue.fromJson(await c.getIssue(issueId)),
  );

  Future<TerfinIssue> commentOnIssue(int issueId, String message) => _withClient(
    (c) async => TerfinIssue.fromJson(await c.commentOnIssue(issueId, message)),
  );

  Future<TerfinIssue> setIssueStatus(int issueId, String status) => _withClient(
    (c) async => TerfinIssue.fromJson(await c.setIssueStatus(issueId, status)),
  );

  Future<void> deleteIssue(int issueId) =>
      _withClient((c) => c.deleteIssue(issueId));

  /// Cached for the session, since these flags only change when an admin
  /// reconfigures Radarr or Sonarr.
  Future<Map<String, dynamic>> getPublicSettings() async {
    final cached = _cachedPublicSettings;
    if (cached != null) return cached;
    final settings = await _withClient((c) => c.getPublicSettings());
    _cachedPublicSettings = settings;
    return settings;
  }

  Future<List<TerfinServiceServer>> getRadarrServers() => _withClient(
    (c) async => (await c.getRadarrServers())
        .cast<Map<String, dynamic>>()
        .map(TerfinServiceServer.fromJson)
        .toList(),
  );

  Future<TerfinServiceServerDetails> getRadarrServerDetails(int serverId) =>
      _withClient(
        (c) async => TerfinServiceServerDetails.fromJson(
          await c.getRadarrServerDetails(serverId),
        ),
      );

  Future<List<TerfinServiceServer>> getSonarrServers() => _withClient(
    (c) async => (await c.getSonarrServers())
        .cast<Map<String, dynamic>>()
        .map(TerfinServiceServer.fromJson)
        .toList(),
  );

  Future<TerfinServiceServerDetails> getSonarrServerDetails(int serverId) =>
      _withClient(
        (c) async => TerfinServiceServerDetails.fromJson(
          await c.getSonarrServerDetails(serverId),
        ),
      );

  Future<List<TerfinRadarrSettings>> getRadarrSettings() => _withClient(
    (c) async => (await c.getRadarrSettings())
        .cast<Map<String, dynamic>>()
        .map(TerfinRadarrSettings.fromJson)
        .toList(),
  );

  Future<List<TerfinSonarrSettings>> getSonarrSettings() => _withClient(
    (c) async => (await c.getSonarrSettings())
        .cast<Map<String, dynamic>>()
        .map(TerfinSonarrSettings.fromJson)
        .toList(),
  );

  Future<List<dynamic>> getRadarrCalendar({String? start, String? end}) =>
      _withClient((c) => c.getRadarrCalendar(start: start, end: end));

  Future<List<dynamic>> getSonarrCalendar({String? start, String? end}) =>
      _withClient((c) => c.getSonarrCalendar(start: start, end: end));

  Future<TerfinStatus> getStatus() => _withClient((c) => c.getStatus());

  Future<void> logout() => logoutMoonfin();

  void close() {
    _httpClient?.close();
    _httpClient = null;
  }
}
