import 'package:flutter/foundation.dart';

import '../repositories/terfin_repository.dart';
import '../services/terfin/terfin_api_models.dart';
import '../services/terfin/terfin_error.dart';

class TerfinCollectionRequestResult {
  final int requested;
  final int total;
  final TerfinRequestErrorKind? firstErrorKind;

  const TerfinCollectionRequestResult({
    required this.requested,
    required this.total,
    this.firstErrorKind,
  });

  bool get allSucceeded => requested >= total;
}

class TerfinCollectionState {
  final bool isLoading;
  final Object? error;
  final TerfinCollection? collection;
  final TerfinUser? currentUser;
  final TerfinQuota? quota;
  final bool isRequesting;
  final int requestProgressCurrent;
  final int requestProgressTotal;

  const TerfinCollectionState({
    this.isLoading = false,
    this.error,
    this.collection,
    this.currentUser,
    this.quota,
    this.isRequesting = false,
    this.requestProgressCurrent = 0,
    this.requestProgressTotal = 0,
  });

  TerfinCollectionState copyWith({
    bool? isLoading,
    Object? error,
    TerfinCollection? collection,
    TerfinUser? currentUser,
    TerfinQuota? quota,
    bool? isRequesting,
    int? requestProgressCurrent,
    int? requestProgressTotal,
  }) => TerfinCollectionState(
    isLoading: isLoading ?? this.isLoading,
    error: error,
    collection: collection ?? this.collection,
    currentUser: currentUser ?? this.currentUser,
    quota: quota ?? this.quota,
    isRequesting: isRequesting ?? this.isRequesting,
    requestProgressCurrent:
        requestProgressCurrent ?? this.requestProgressCurrent,
    requestProgressTotal: requestProgressTotal ?? this.requestProgressTotal,
  );

  /// Parts the user could still request for the given flavor. Blocklisted
  /// parts are excluded entirely, and anything pending, processing, or
  /// available for that flavor isn't requestable again.
  ///
  /// Deleted counts as requestable. The files are gone, which is the whole
  /// reason to ask for it a second time.
  List<TerfinDiscoverItem> requestableParts({required bool is4k}) {
    final parts = collection?.parts ?? const [];
    return parts.where((p) {
      final info = p.mediaInfo;
      if (info == null) return true;
      if (info.status == TerfinMediaStatus.blocklisted) return false;
      final status =
          (is4k ? info.status4k : info.status) ?? TerfinMediaStatus.unknown;
      return status == TerfinMediaStatus.unknown ||
          status == TerfinMediaStatus.deleted;
    }).toList();
  }

  List<TerfinDiscoverItem> get visibleParts {
    final parts = collection?.parts ?? const [];
    return parts
        .where((p) => p.mediaInfo?.status != TerfinMediaStatus.blocklisted)
        .toList();
  }

  int get availableCount {
    final parts = collection?.parts ?? const [];
    return parts
        .where((p) => TerfinMediaStatus.isAvailable(p.mediaInfo?.status))
        .length;
  }
}

class TerfinCollectionViewModel extends ChangeNotifier {
  final TerfinRepository _repo;
  final int collectionId;

  TerfinCollectionState _state = const TerfinCollectionState();
  TerfinCollectionState get state => _state;

  TerfinCollectionViewModel(this._repo, this.collectionId);

  bool get canRequestMovies {
    final user = _state.currentUser;
    if (user == null) return false;
    return user.hasPermission(TerfinPermission.request) ||
        user.hasPermission(TerfinPermission.requestMovie);
  }

  bool get canRequest4kMovies => _state.currentUser?.canRequest4kMovies ?? false;

  bool get canRequestAdvanced =>
      _state.currentUser?.hasAdvancedRequestPermission ?? false;

  Future<void> load() async {
    _state = _state.copyWith(isLoading: true, error: null);
    notifyListeners();

    try {
      await _repo.ensureInitialized();

      TerfinUser? user = _state.currentUser;
      if (user == null) {
        try {
          user = await _repo.getCurrentUser();
        } catch (_) {}
      }

      final collection = await _repo.getCollectionDetails(collectionId);
      _state = TerfinCollectionState(
        collection: collection,
        currentUser: user,
        quota: _state.quota,
      );
      notifyListeners();

      _loadQuota(user);
    } catch (e) {
      _state = TerfinCollectionState(error: e);
      notifyListeners();
    }
  }

  Future<void> _loadQuota(TerfinUser? user) async {
    if (user == null || _state.quota != null) return;
    try {
      final quota = await _repo.getUserQuota(user.id);
      _state = _state.copyWith(quota: quota);
      notifyListeners();
    } catch (_) {}
  }

  /// Fires one request per movie sequentially. Duplicates count as success
  /// and a quota failure stops the run since the rest would fail the same way.
  Future<TerfinCollectionRequestResult> requestParts(
    List<int> tmdbIds, {
    bool is4k = false,
    int? profileId,
    String? rootFolder,
    int? serverId,
  }) async {
    if (_state.isRequesting || tmdbIds.isEmpty) {
      return TerfinCollectionRequestResult(requested: 0, total: tmdbIds.length);
    }

    _state = _state.copyWith(
      isRequesting: true,
      requestProgressCurrent: 0,
      requestProgressTotal: tmdbIds.length,
    );
    notifyListeners();

    var ok = 0;
    TerfinRequestErrorKind? firstErrorKind;

    for (var i = 0; i < tmdbIds.length; i++) {
      _state = _state.copyWith(requestProgressCurrent: i + 1);
      notifyListeners();

      try {
        await _repo.createRequest(
          mediaId: tmdbIds[i],
          mediaType: 'movie',
          is4k: is4k,
          profileId: profileId,
          rootFolder: rootFolder,
          serverId: serverId,
        );
        ok++;
      } on TerfinRequestException catch (e) {
        if (e.kind == TerfinRequestErrorKind.duplicate) {
          ok++;
          continue;
        }
        firstErrorKind ??= e.kind;
        if (e.kind == TerfinRequestErrorKind.quotaExceeded) break;
      } catch (_) {
        firstErrorKind ??= TerfinRequestErrorKind.unknown;
      }
    }

    _state = _state.copyWith(isRequesting: false);
    notifyListeners();

    await load();

    return TerfinCollectionRequestResult(
      requested: ok,
      total: tmdbIds.length,
      firstErrorKind: firstErrorKind,
    );
  }
}
