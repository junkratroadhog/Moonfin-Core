import 'package:json_annotation/json_annotation.dart';

part 'terfin_api_models.g.dart';

/// Terfin media status codes, as the server reports them on `mediaInfo.status`
/// and `mediaInfo.status4k`.
abstract final class TerfinMediaStatus {
  static const unknown = 1;
  static const pending = 2;
  static const processing = 3;
  static const partiallyAvailable = 4;
  static const available = 5;
  static const blocklisted = 6;
  static const deleted = 7;

  /// The statuses worth a marker. Anything else has nothing useful to say on
  /// a card corner.
  static bool hasDot(int? status) =>
      status == pending ||
      status == processing ||
      status == partiallyAvailable ||
      status == available;

  /// Whether the library actually holds this, in full or in part.
  ///
  /// [deleted] and [blocklisted] sort above [available], so a `>=` test quietly
  /// reads a season that has been removed as one that is still there.
  static bool isAvailable(int? status) =>
      status == available || status == partiallyAvailable;
}

@JsonSerializable()
class TerfinRequest {
  static const statusPending = 1;
  static const statusApproved = 2;
  static const statusDeclined = 3;
  static const statusFailed = 4;
  static const statusCompleted = 5;

  final int id;
  final int status;
  final String? createdAt;
  final String? updatedAt;
  final String type;
  final TerfinMedia? media;
  final TerfinUser? requestedBy;
  final TerfinUser? modifiedBy;
  final int? seasonCount;
  final String? externalId;
  final bool is4k;
  final List<TerfinSeasonRequest>? seasons;

  const TerfinRequest({
    required this.id,
    required this.status,
    this.createdAt,
    this.updatedAt,
    required this.type,
    this.media,
    this.requestedBy,
    this.modifiedBy,
    this.seasonCount,
    this.externalId,
    this.is4k = false,
    this.seasons,
  });

  factory TerfinRequest.fromJson(Map<String, dynamic> json) =>
      _$TerfinRequestFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinRequestToJson(this);
}

@JsonSerializable()
class TerfinSeasonRequest {
  final int id;
  final int seasonNumber;
  final int status;
  final String? createdAt;
  final String? updatedAt;

  const TerfinSeasonRequest({
    required this.id,
    required this.seasonNumber,
    required this.status,
    this.createdAt,
    this.updatedAt,
  });

  factory TerfinSeasonRequest.fromJson(Map<String, dynamic> json) =>
      _$TerfinSeasonRequestFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinSeasonRequestToJson(this);
}

@JsonSerializable()
class TerfinMedia {
  final int id;
  final String? mediaType;
  final int? tmdbId;
  final int? tvdbId;
  final String? imdbId;
  final int? status;
  final int? status4k;
  final List<TerfinDownloadingItem>? downloadStatus;
  final List<TerfinDownloadingItem>? downloadStatus4k;
  final String? mediaAddedAt;
  final int? serviceId;
  final int? serviceId4k;
  final int? externalServiceId;
  final int? externalServiceId4k;
  final String? externalServiceSlug;
  final String? externalServiceSlug4k;
  final String? ratingKey;
  final String? ratingKey4k;
  final String? title;
  final String? name;
  final String? posterPath;
  final String? backdropPath;
  final String? overview;
  final String? releaseDate;
  final String? firstAirDate;
  final String? originalLanguage;
  final List<int>? genreIds;
  final double? voteAverage;
  final TerfinExternalIds? externalIds;
  @JsonKey(name: 'requests')
  final List<TerfinRequest>? requestList;

  const TerfinMedia({
    required this.id,
    this.mediaType,
    this.tmdbId,
    this.tvdbId,
    this.imdbId,
    this.status,
    this.status4k,
    this.downloadStatus,
    this.downloadStatus4k,
    this.mediaAddedAt,
    this.serviceId,
    this.serviceId4k,
    this.externalServiceId,
    this.externalServiceId4k,
    this.externalServiceSlug,
    this.externalServiceSlug4k,
    this.ratingKey,
    this.ratingKey4k,
    this.title,
    this.name,
    this.posterPath,
    this.backdropPath,
    this.overview,
    this.releaseDate,
    this.firstAirDate,
    this.originalLanguage,
    this.genreIds,
    this.voteAverage,
    this.externalIds,
    this.requestList,
  });

  factory TerfinMedia.fromJson(Map<String, dynamic> json) =>
      _$TerfinMediaFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinMediaToJson(this);
}

/// One Radarr/Sonarr queue entry, reported by Terfin while a request downloads.
/// Only what the progress bars need: the byte counts, and the download id to
/// count a season pack once.
@JsonSerializable()
class TerfinDownloadingItem {
  final int? size;
  final int? sizeLeft;

  /// The download client's id. Sonarr lists a season pack once per episode,
  /// all with the same id and the whole pack's size. Null for a release held
  /// back by a delay profile, which is not downloading yet.
  final String? downloadId;

  const TerfinDownloadingItem({this.size, this.sizeLeft, this.downloadId});

  factory TerfinDownloadingItem.fromJson(Map<String, dynamic> json) =>
      _$TerfinDownloadingItemFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinDownloadingItemToJson(this);
}

@JsonSerializable()
class TerfinExternalIds {
  final int? tvdbId;
  final int? tmdbId;
  final String? imdbId;

  const TerfinExternalIds({this.tvdbId, this.tmdbId, this.imdbId});

  factory TerfinExternalIds.fromJson(Map<String, dynamic> json) =>
      _$TerfinExternalIdsFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinExternalIdsToJson(this);
}

@JsonSerializable()
class TerfinUser {
  final int id;
  final String? displayName;
  final String? username;
  final String? email;
  final String? avatar;
  final String? apiKey;
  final int? permissions;
  @JsonKey(readValue: _readUserSetting)
  final String? streamingRegion;

  const TerfinUser({
    required this.id,
    this.displayName,
    this.username,
    this.email,
    this.avatar,
    this.apiKey,
    this.permissions,
    this.streamingRegion,
  });

  String get bestName => displayName ?? username ?? email ?? 'Unknown';

  /// Mirrors Terfin's own bitmask check. There is deliberately no shortcut for
  /// user id 1, since Terfin grants the owner nothing beyond their bits.
  bool hasPermission(int permission) {
    final perms = permissions ?? 0;
    if (perms & TerfinPermission.admin != 0) return true;
    return perms & permission != 0;
  }

  bool get isAdmin => hasPermission(TerfinPermission.admin);

  bool get canRequest4k =>
      hasPermission(TerfinPermission.request4k) ||
      hasPermission(TerfinPermission.request4kMovie) ||
      hasPermission(TerfinPermission.request4kTv);

  bool get canRequest4kMovies =>
      hasPermission(TerfinPermission.request4k) ||
      hasPermission(TerfinPermission.request4kMovie);

  bool get canRequest4kTv =>
      hasPermission(TerfinPermission.request4k) ||
      hasPermission(TerfinPermission.request4kTv);

  bool get hasAdvancedRequestPermission =>
      hasPermission(TerfinPermission.requestAdvanced) ||
      hasPermission(TerfinPermission.manageRequests);

  bool get canViewAllRequests =>
      hasPermission(TerfinPermission.manageRequests) ||
      hasPermission(TerfinPermission.requestView);

  bool get canManageIssues => hasPermission(TerfinPermission.manageIssues);

  bool get canCreateIssues =>
      hasPermission(TerfinPermission.createIssues) ||
      hasPermission(TerfinPermission.manageIssues);

  bool get canViewAllIssues =>
      hasPermission(TerfinPermission.manageIssues) ||
      hasPermission(TerfinPermission.viewIssues);

  factory TerfinUser.fromJson(Map<String, dynamic> json) =>
      _$TerfinUserFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinUserToJson(this);
}

// auth/me nests the user's own settings under settings, but toJson writes them
// flat, so a key is read from either place.
Object? _readUserSetting(Map<dynamic, dynamic> json, String key) =>
    json[key] ?? (json['settings'] as Map?)?[key];

abstract final class TerfinPermission {
  static const none = 0;
  static const admin = 2;
  static const manageSettings = 4;
  static const manageUsers = 8;
  static const manageRequests = 16;
  static const request = 32;
  static const autoApprove = 128;
  static const request4k = 1024;
  static const request4kMovie = 2048;
  static const request4kTv = 4096;
  static const requestAdvanced = 8192;
  static const requestView = 16384;
  static const requestMovie = 262144;
  static const requestTv = 524288;
  static const manageIssues = 1048576;
  static const viewIssues = 2097152;
  static const createIssues = 4194304;
  static const recentView = 67108864;
}

@JsonSerializable()
class TerfinDiscoverPage {
  final List<TerfinDiscoverItem> results;
  final int totalPages;
  final int totalResults;
  final int page;

  const TerfinDiscoverPage({
    this.results = const [],
    this.totalPages = 0,
    this.totalResults = 0,
    this.page = 1,
  });

  factory TerfinDiscoverPage.fromJson(Map<String, dynamic> json) =>
      _$TerfinDiscoverPageFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinDiscoverPageToJson(this);
}

@JsonSerializable()
class TerfinDiscoverItem {
  final int id;
  final String? mediaType;
  final String? title;
  final String? name;
  final String? originalTitle;
  final String? originalName;
  final String? posterPath;
  final String? backdropPath;
  final String? overview;
  final String? releaseDate;
  final String? firstAirDate;
  final String? originalLanguage;
  final List<int> genreIds;
  final double? voteAverage;
  final int? voteCount;
  final double? popularity;
  final bool adult;
  final TerfinMediaInfo? mediaInfo;
  final String? character;
  final String? job;
  final String? department;

  /// The id of the Terfin request this item came from, when it was built from a
  /// request (the Recent Requests row). Set locally, never (de)serialized —
  /// lets an admin delete the request straight from the poster.
  @JsonKey(includeFromJson: false, includeToJson: false)
  final int? requestId;

  const TerfinDiscoverItem({
    required this.id,
    this.mediaType,
    this.title,
    this.name,
    this.originalTitle,
    this.originalName,
    this.posterPath,
    this.backdropPath,
    this.overview,
    this.releaseDate,
    this.firstAirDate,
    this.originalLanguage,
    this.genreIds = const [],
    this.voteAverage,
    this.voteCount,
    this.popularity,
    this.adult = false,
    this.mediaInfo,
    this.character,
    this.job,
    this.department,
    this.requestId,
  });

  String get displayTitle => title ?? name ?? '';

  bool get isAvailable => TerfinMediaStatus.isAvailable(mediaInfo?.status);

  bool get isBlacklisted =>
      mediaInfo?.status == TerfinMediaStatus.blocklisted;

  factory TerfinDiscoverItem.fromJson(Map<String, dynamic> json) =>
      _$TerfinDiscoverItemFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinDiscoverItemToJson(this);
}

@JsonSerializable()
class TerfinMovieDetails {
  final int id;
  final String? mediaType;
  final String title;
  final String? tagline;
  final String? posterPath;
  final String? backdropPath;
  final String? overview;
  final String? releaseDate;
  final String? status;
  final int? runtime;
  final int? budget;
  final int? revenue;
  final double? voteAverage;
  final int? voteCount;
  final double? popularity;
  final List<TerfinGenre> genres;
  final TerfinCredits? credits;
  final TerfinExternalIds? externalIds;
  final TerfinMediaInfo? mediaInfo;
  final List<TerfinKeyword> keywords;
  final List<TerfinVideo> relatedVideos;
  final TerfinCollectionRef? collection;
  final List<TerfinWatchRegion> watchProviders;

  const TerfinMovieDetails({
    required this.id,
    this.mediaType = 'movie',
    required this.title,
    this.tagline,
    this.posterPath,
    this.backdropPath,
    this.overview,
    this.releaseDate,
    this.status,
    this.runtime,
    this.budget,
    this.revenue,
    this.voteAverage,
    this.voteCount,
    this.popularity,
    this.genres = const [],
    this.credits,
    this.externalIds,
    this.mediaInfo,
    this.keywords = const [],
    this.relatedVideos = const [],
    this.collection,
    this.watchProviders = const [],
  });

  factory TerfinMovieDetails.fromJson(Map<String, dynamic> json) =>
      _$TerfinMovieDetailsFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinMovieDetailsToJson(this);
}

@JsonSerializable()
class TerfinTvDetails {
  final int id;
  final String? mediaType;
  final String? name;
  final String? title;
  final String? posterPath;
  final String? backdropPath;
  final String? overview;
  final String? tagline;
  final String? firstAirDate;
  final String? lastAirDate;
  final String? status;
  final int? numberOfSeasons;
  final int? numberOfEpisodes;
  final double? voteAverage;
  final int? voteCount;
  final double? popularity;
  final List<TerfinGenre> genres;
  final TerfinCredits? credits;
  final List<TerfinNetwork> networks;
  final TerfinExternalIds? externalIds;
  final TerfinMediaInfo? mediaInfo;
  final List<TerfinKeyword> keywords;
  final List<TerfinVideo> relatedVideos;
  final List<TerfinSeason> seasons;
  final List<TerfinWatchRegion> watchProviders;

  const TerfinTvDetails({
    required this.id,
    this.mediaType = 'tv',
    this.name,
    this.title,
    this.posterPath,
    this.backdropPath,
    this.overview,
    this.tagline,
    this.firstAirDate,
    this.lastAirDate,
    this.status,
    this.numberOfSeasons,
    this.numberOfEpisodes,
    this.voteAverage,
    this.voteCount,
    this.popularity,
    this.genres = const [],
    this.credits,
    this.networks = const [],
    this.externalIds,
    this.mediaInfo,
    this.keywords = const [],
    this.relatedVideos = const [],
    this.seasons = const [],
    this.watchProviders = const [],
  });

  String get displayTitle => name ?? title ?? '';

  factory TerfinTvDetails.fromJson(Map<String, dynamic> json) =>
      _$TerfinTvDetailsFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinTvDetailsToJson(this);
}

@JsonSerializable()
class TerfinGenre {
  final int id;
  final String name;
  final List<String> backdrops;

  const TerfinGenre({
    required this.id,
    required this.name,
    this.backdrops = const [],
  });

  factory TerfinGenre.fromJson(Map<String, dynamic> json) =>
      _$TerfinGenreFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinGenreToJson(this);
}

@JsonSerializable()
class TerfinNetwork {
  final int id;
  final String name;
  final String? logoPath;
  final String? originCountry;

  const TerfinNetwork({
    required this.id,
    required this.name,
    this.logoPath,
    this.originCountry,
  });

  factory TerfinNetwork.fromJson(Map<String, dynamic> json) =>
      _$TerfinNetworkFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinNetworkToJson(this);
}

@JsonSerializable()
class TerfinStudio {
  final int id;
  final String name;
  final String? logoPath;

  const TerfinStudio({required this.id, required this.name, this.logoPath});

  factory TerfinStudio.fromJson(Map<String, dynamic> json) =>
      _$TerfinStudioFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinStudioToJson(this);
}

/// The services streaming a title in one country, which TMDB gets from
/// JustWatch.
@JsonSerializable()
class TerfinWatchRegion {
  @JsonKey(name: 'iso_3166_1')
  final String region;
  final List<TerfinWatchProvider> flatrate;

  const TerfinWatchRegion({required this.region, this.flatrate = const []});

  factory TerfinWatchRegion.fromJson(Map<String, dynamic> json) =>
      _$TerfinWatchRegionFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinWatchRegionToJson(this);
}

@JsonSerializable()
class TerfinWatchProvider {
  final int id;
  final String name;
  final String? logoPath;

  const TerfinWatchProvider({
    required this.id,
    required this.name,
    this.logoPath,
  });

  factory TerfinWatchProvider.fromJson(Map<String, dynamic> json) =>
      _$TerfinWatchProviderFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinWatchProviderToJson(this);
}

@JsonSerializable()
class TerfinKeyword {
  final int id;
  final String name;

  const TerfinKeyword({required this.id, required this.name});

  factory TerfinKeyword.fromJson(Map<String, dynamic> json) =>
      _$TerfinKeywordFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinKeywordToJson(this);
}

@JsonSerializable()
class TerfinVideo {
  final String? url;
  final String? key;
  final String? name;
  final int? size;
  final String? type;
  final String? site;

  const TerfinVideo({
    this.url,
    this.key,
    this.name,
    this.size,
    this.type,
    this.site,
  });

  factory TerfinVideo.fromJson(Map<String, dynamic> json) =>
      _$TerfinVideoFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinVideoToJson(this);
}

@JsonSerializable()
class TerfinCredits {
  final List<TerfinCastMember> cast;
  final List<TerfinCrewMember> crew;

  const TerfinCredits({this.cast = const [], this.crew = const []});

  factory TerfinCredits.fromJson(Map<String, dynamic> json) =>
      _$TerfinCreditsFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinCreditsToJson(this);
}

@JsonSerializable()
class TerfinCastMember {
  final int id;
  final String name;
  final String? character;
  final String? profilePath;
  final int? order;

  const TerfinCastMember({
    required this.id,
    required this.name,
    this.character,
    this.profilePath,
    this.order,
  });

  factory TerfinCastMember.fromJson(Map<String, dynamic> json) =>
      _$TerfinCastMemberFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinCastMemberToJson(this);
}

@JsonSerializable()
class TerfinCrewMember {
  final int id;
  final String name;
  final String? department;
  final String? job;
  final String? profilePath;

  const TerfinCrewMember({
    required this.id,
    required this.name,
    this.department,
    this.job,
    this.profilePath,
  });

  factory TerfinCrewMember.fromJson(Map<String, dynamic> json) =>
      _$TerfinCrewMemberFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinCrewMemberToJson(this);
}

/// Per-season availability, as Terfin reports it on a series' media info. The
/// request list can only approximate this, so it is what the season markers
/// read.
///
/// Season numbers here are TMDB's. A series that TVDB splits differently, which
/// is common for anime, can disagree with the library's own season numbering.
@JsonSerializable()
class TerfinSeasonAvailability {
  final int seasonNumber;
  final int? status;
  final int? status4k;

  const TerfinSeasonAvailability({
    required this.seasonNumber,
    this.status,
    this.status4k,
  });

  factory TerfinSeasonAvailability.fromJson(Map<String, dynamic> json) =>
      _$TerfinSeasonAvailabilityFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinSeasonAvailabilityToJson(this);
}

@JsonSerializable()
class TerfinMediaInfo {
  final int? id;
  final int? tmdbId;
  final int? tvdbId;
  final int? status;
  final int? status4k;
  final List<TerfinDownloadingItem>? downloadStatus;
  final List<TerfinDownloadingItem>? downloadStatus4k;
  final List<TerfinRequest>? requests;
  final List<TerfinSeasonAvailability>? seasons;
  final String? jellyfinMediaId;
  final String? jellyfinMediaId4k;

  const TerfinMediaInfo({
    this.id,
    this.tmdbId,
    this.tvdbId,
    this.status,
    this.status4k,
    this.downloadStatus,
    this.downloadStatus4k,
    this.requests,
    this.seasons,
    this.jellyfinMediaId,
    this.jellyfinMediaId4k,
  });

  factory TerfinMediaInfo.fromJson(Map<String, dynamic> json) =>
      _$TerfinMediaInfoFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinMediaInfoToJson(this);
}

@JsonSerializable()
class TerfinPersonDetails {
  final int id;
  final String name;
  final String? biography;
  final String? birthday;
  final String? deathday;
  final String? placeOfBirth;
  final String? profilePath;
  final String? knownForDepartment;
  final double? popularity;

  const TerfinPersonDetails({
    required this.id,
    required this.name,
    this.biography,
    this.birthday,
    this.deathday,
    this.placeOfBirth,
    this.profilePath,
    this.knownForDepartment,
    this.popularity,
  });

  factory TerfinPersonDetails.fromJson(Map<String, dynamic> json) =>
      _$TerfinPersonDetailsFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinPersonDetailsToJson(this);
}

@JsonSerializable()
class TerfinPersonCombinedCredits {
  final List<TerfinDiscoverItem> cast;
  final List<TerfinDiscoverItem> crew;

  const TerfinPersonCombinedCredits({
    this.cast = const [],
    this.crew = const [],
  });

  factory TerfinPersonCombinedCredits.fromJson(Map<String, dynamic> json) =>
      _$TerfinPersonCombinedCreditsFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinPersonCombinedCreditsToJson(this);
}

@JsonSerializable()
class TerfinPageInfo {
  final int pages;
  final int pageSize;
  final int results;
  final int page;

  const TerfinPageInfo({
    required this.pages,
    required this.pageSize,
    required this.results,
    required this.page,
  });

  factory TerfinPageInfo.fromJson(Map<String, dynamic> json) =>
      _$TerfinPageInfoFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinPageInfoToJson(this);
}

@JsonSerializable()
class TerfinRequestListResponse {
  final TerfinPageInfo? pageInfo;
  final List<TerfinRequest> results;

  const TerfinRequestListResponse({this.pageInfo, this.results = const []});

  factory TerfinRequestListResponse.fromJson(Map<String, dynamic> json) =>
      _$TerfinRequestListResponseFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinRequestListResponseToJson(this);
}

@JsonSerializable()
class TerfinCreateRequest {
  final int mediaId;
  final String mediaType;
  @JsonKey(toJson: _seasonsToJson, fromJson: _seasonsFromJson)
  final Object? seasons;
  final int? tvdbId;
  final String? imdbId;
  final bool is4k;
  final int? profileId;
  final int? rootFolderId;
  final int? serverId;

  const TerfinCreateRequest({
    required this.mediaId,
    required this.mediaType,
    this.seasons,
    this.tvdbId,
    this.imdbId,
    this.is4k = false,
    this.profileId,
    this.rootFolderId,
    this.serverId,
  });

  factory TerfinCreateRequest.allSeasons({
    required int mediaId,
    required String mediaType,
    bool is4k = false,
    int? profileId,
    int? rootFolderId,
    int? serverId,
  }) =>
      TerfinCreateRequest(
        mediaId: mediaId,
        mediaType: mediaType,
        seasons: 'all',
        is4k: is4k,
        profileId: profileId,
        rootFolderId: rootFolderId,
        serverId: serverId,
      );

  factory TerfinCreateRequest.specificSeasons({
    required int mediaId,
    required String mediaType,
    required List<int> seasonNumbers,
    bool is4k = false,
    int? profileId,
    int? rootFolderId,
    int? serverId,
  }) =>
      TerfinCreateRequest(
        mediaId: mediaId,
        mediaType: mediaType,
        seasons: seasonNumbers,
        is4k: is4k,
        profileId: profileId,
        rootFolderId: rootFolderId,
        serverId: serverId,
      );

  factory TerfinCreateRequest.fromJson(Map<String, dynamic> json) =>
      _$TerfinCreateRequestFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinCreateRequestToJson(this);
}

Object? _seasonsToJson(Object? seasons) => seasons;

Object? _seasonsFromJson(Object? json) => json;

@JsonSerializable()
class TerfinMainSettingsDto {
  final String apiKey;
  final String? appLanguage;
  final String? applicationTitle;
  final String? applicationUrl;
  final bool? hideAvailable;
  final bool? partialRequestsEnabled;
  final bool? localLogin;
  final int? mediaServerType;
  final bool? newPlexLogin;
  final int? defaultPermissions;
  final bool? enableSpecialEpisodes;

  const TerfinMainSettingsDto({
    required this.apiKey,
    this.appLanguage,
    this.applicationTitle,
    this.applicationUrl,
    this.hideAvailable,
    this.partialRequestsEnabled,
    this.localLogin,
    this.mediaServerType,
    this.newPlexLogin,
    this.defaultPermissions,
    this.enableSpecialEpisodes,
  });

  factory TerfinMainSettingsDto.fromJson(Map<String, dynamic> json) =>
      _$TerfinMainSettingsDtoFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinMainSettingsDtoToJson(this);
}

@JsonSerializable()
class TerfinStatusDto {
  final TerfinAppData? appData;

  const TerfinStatusDto({this.appData});

  factory TerfinStatusDto.fromJson(Map<String, dynamic> json) =>
      _$TerfinStatusDtoFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinStatusDtoToJson(this);
}

@JsonSerializable()
class TerfinAppData {
  final String? version;
  final bool initialized;

  const TerfinAppData({this.version, this.initialized = false});

  factory TerfinAppData.fromJson(Map<String, dynamic> json) =>
      _$TerfinAppDataFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinAppDataToJson(this);
}

@JsonSerializable()
class TerfinRadarrSettings {
  final int id;
  final String name;
  final String hostname;
  final int port;
  final String apiKey;
  final bool useSsl;
  final String? baseUrl;
  final int activeProfileId;
  final String activeProfileName;
  final String activeDirectory;
  final int? activeAnimeProfileId;
  final String? activeAnimeProfileName;
  final String? activeAnimeDirectory;
  final bool is4k;
  final String minimumAvailability;
  final bool isDefault;
  final String? externalUrl;
  final bool syncEnabled;
  final bool preventSearch;
  final bool tagRequests;
  final List<int> tags;
  final List<TerfinQualityProfile> profiles;
  final List<TerfinRootFolder> rootFolders;

  const TerfinRadarrSettings({
    required this.id,
    required this.name,
    required this.hostname,
    required this.port,
    required this.apiKey,
    this.useSsl = false,
    this.baseUrl,
    required this.activeProfileId,
    required this.activeProfileName,
    required this.activeDirectory,
    this.activeAnimeProfileId,
    this.activeAnimeProfileName,
    this.activeAnimeDirectory,
    this.is4k = false,
    required this.minimumAvailability,
    this.isDefault = false,
    this.externalUrl,
    this.syncEnabled = false,
    this.preventSearch = false,
    this.tagRequests = false,
    this.tags = const [],
    this.profiles = const [],
    this.rootFolders = const [],
  });

  factory TerfinRadarrSettings.fromJson(Map<String, dynamic> json) =>
      _$TerfinRadarrSettingsFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinRadarrSettingsToJson(this);
}

@JsonSerializable()
class TerfinSonarrSettings {
  final int id;
  final String name;
  final String hostname;
  final int port;
  final String apiKey;
  final bool useSsl;
  final String? baseUrl;
  final int activeProfileId;
  final String activeProfileName;
  final String activeDirectory;
  final int? activeAnimeProfileId;
  final String? activeAnimeProfileName;
  final String? activeAnimeDirectory;
  final int? activeLanguageProfileId;
  final bool is4k;
  final bool enableSeasonFolders;
  final bool isDefault;
  final String? externalUrl;
  final bool syncEnabled;
  final bool preventSearch;
  final bool tagRequests;
  final List<int> tags;
  final List<TerfinQualityProfile> profiles;
  final List<TerfinRootFolder> rootFolders;

  const TerfinSonarrSettings({
    required this.id,
    required this.name,
    required this.hostname,
    required this.port,
    required this.apiKey,
    this.useSsl = false,
    this.baseUrl,
    required this.activeProfileId,
    required this.activeProfileName,
    required this.activeDirectory,
    this.activeAnimeProfileId,
    this.activeAnimeProfileName,
    this.activeAnimeDirectory,
    this.activeLanguageProfileId,
    this.is4k = false,
    this.enableSeasonFolders = false,
    this.isDefault = false,
    this.externalUrl,
    this.syncEnabled = false,
    this.preventSearch = false,
    this.tagRequests = false,
    this.tags = const [],
    this.profiles = const [],
    this.rootFolders = const [],
  });

  factory TerfinSonarrSettings.fromJson(Map<String, dynamic> json) =>
      _$TerfinSonarrSettingsFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinSonarrSettingsToJson(this);
}

@JsonSerializable()
class TerfinQualityProfile {
  final int id;
  final String name;

  const TerfinQualityProfile({required this.id, required this.name});

  factory TerfinQualityProfile.fromJson(Map<String, dynamic> json) =>
      _$TerfinQualityProfileFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinQualityProfileToJson(this);
}

@JsonSerializable()
class TerfinRootFolder {
  final int id;
  final String path;
  final int? freeSpace;
  final int? totalSpace;

  const TerfinRootFolder({
    required this.id,
    required this.path,
    this.freeSpace,
    this.totalSpace,
  });

  factory TerfinRootFolder.fromJson(Map<String, dynamic> json) =>
      _$TerfinRootFolderFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinRootFolderToJson(this);
}

@JsonSerializable()
class TerfinTag {
  final int id;
  final String label;

  const TerfinTag({required this.id, required this.label});

  factory TerfinTag.fromJson(Map<String, dynamic> json) =>
      _$TerfinTagFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinTagToJson(this);
}

@JsonSerializable()
class TerfinServiceServer {
  final int id;
  final String name;
  final bool is4k;
  final bool isDefault;
  final int activeProfileId;
  final String activeDirectory;
  final int? activeAnimeProfileId;
  final String? activeAnimeDirectory;
  final int? activeLanguageProfileId;
  final int? activeAnimeLanguageProfileId;
  final List<int> activeTags;
  final List<int>? activeAnimeTags;

  const TerfinServiceServer({
    required this.id,
    required this.name,
    this.is4k = false,
    this.isDefault = false,
    required this.activeProfileId,
    required this.activeDirectory,
    this.activeAnimeProfileId,
    this.activeAnimeDirectory,
    this.activeLanguageProfileId,
    this.activeAnimeLanguageProfileId,
    this.activeTags = const [],
    this.activeAnimeTags,
  });

  factory TerfinServiceServer.fromJson(Map<String, dynamic> json) =>
      _$TerfinServiceServerFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinServiceServerToJson(this);
}

@JsonSerializable()
class TerfinServiceServerDetails {
  final TerfinServiceServer server;
  final List<TerfinQualityProfile> profiles;
  final List<TerfinRootFolder> rootFolders;
  final List<TerfinLanguageProfile>? languageProfiles;
  final List<TerfinTag> tags;

  const TerfinServiceServerDetails({
    required this.server,
    this.profiles = const [],
    this.rootFolders = const [],
    this.languageProfiles,
    this.tags = const [],
  });

  factory TerfinServiceServerDetails.fromJson(Map<String, dynamic> json) =>
      _$TerfinServiceServerDetailsFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinServiceServerDetailsToJson(this);
}

@JsonSerializable()
class TerfinLanguageProfile {
  final int id;
  final String name;

  const TerfinLanguageProfile({required this.id, required this.name});

  factory TerfinLanguageProfile.fromJson(Map<String, dynamic> json) =>
      _$TerfinLanguageProfileFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinLanguageProfileToJson(this);
}

@JsonSerializable()
class TerfinSeason {
  final int? id;
  final int seasonNumber;
  final int? episodeCount;
  final String? name;
  final String? airDate;

  const TerfinSeason({
    this.id,
    required this.seasonNumber,
    this.episodeCount,
    this.name,
    this.airDate,
  });

  factory TerfinSeason.fromJson(Map<String, dynamic> json) =>
      _$TerfinSeasonFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinSeasonToJson(this);
}

@JsonSerializable()
class TerfinRequestCounts {
  final int total;
  final int movie;
  final int tv;
  final int pending;
  final int approved;
  final int declined;
  final int processing;
  final int available;
  final int completed;

  const TerfinRequestCounts({
    this.total = 0,
    this.movie = 0,
    this.tv = 0,
    this.pending = 0,
    this.approved = 0,
    this.declined = 0,
    this.processing = 0,
    this.available = 0,
    this.completed = 0,
  });

  factory TerfinRequestCounts.fromJson(Map<String, dynamic> json) =>
      _$TerfinRequestCountsFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinRequestCountsToJson(this);
}

@JsonSerializable()
class TerfinQuotaDetail {
  final int? days;
  final int? limit;
  final int used;
  final int? remaining;
  final bool restricted;

  const TerfinQuotaDetail({
    this.days,
    this.limit,
    this.used = 0,
    this.remaining,
    this.restricted = false,
  });

  bool get isUnlimited => limit == null || limit == 0;

  factory TerfinQuotaDetail.fromJson(Map<String, dynamic> json) =>
      _$TerfinQuotaDetailFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinQuotaDetailToJson(this);
}

@JsonSerializable()
class TerfinQuota {
  final TerfinQuotaDetail? movie;
  final TerfinQuotaDetail? tv;

  const TerfinQuota({this.movie, this.tv});

  factory TerfinQuota.fromJson(Map<String, dynamic> json) =>
      _$TerfinQuotaFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinQuotaToJson(this);
}

@JsonSerializable()
class TerfinCollectionRef {
  final int id;
  final String? name;
  final String? posterPath;
  final String? backdropPath;

  const TerfinCollectionRef({
    required this.id,
    this.name,
    this.posterPath,
    this.backdropPath,
  });

  factory TerfinCollectionRef.fromJson(Map<String, dynamic> json) =>
      _$TerfinCollectionRefFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinCollectionRefToJson(this);
}

@JsonSerializable()
class TerfinCollection {
  final int id;
  final String? name;
  final String? overview;
  final String? posterPath;
  final String? backdropPath;
  final List<TerfinDiscoverItem> parts;

  const TerfinCollection({
    required this.id,
    this.name,
    this.overview,
    this.posterPath,
    this.backdropPath,
    this.parts = const [],
  });

  factory TerfinCollection.fromJson(Map<String, dynamic> json) =>
      _$TerfinCollectionFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinCollectionToJson(this);
}

@JsonSerializable()
class TerfinIssue {
  static const typeVideo = 1;
  static const typeAudio = 2;
  static const typeSubtitles = 3;
  static const typeOther = 4;

  static const statusOpen = 1;
  static const statusResolved = 2;

  final int id;
  final int issueType;
  final int status;
  final int problemSeason;
  final int problemEpisode;
  final TerfinMedia? media;
  final TerfinUser? createdBy;
  final TerfinUser? modifiedBy;
  final List<TerfinIssueComment> comments;
  final String? createdAt;
  final String? updatedAt;

  const TerfinIssue({
    required this.id,
    required this.issueType,
    required this.status,
    this.problemSeason = 0,
    this.problemEpisode = 0,
    this.media,
    this.createdBy,
    this.modifiedBy,
    this.comments = const [],
    this.createdAt,
    this.updatedAt,
  });

  bool get isOpen => status == statusOpen;

  factory TerfinIssue.fromJson(Map<String, dynamic> json) =>
      _$TerfinIssueFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinIssueToJson(this);
}

@JsonSerializable()
class TerfinIssueComment {
  final int id;
  final TerfinUser? user;
  final String? message;
  final String? createdAt;
  final String? updatedAt;

  const TerfinIssueComment({
    required this.id,
    this.user,
    this.message,
    this.createdAt,
    this.updatedAt,
  });

  factory TerfinIssueComment.fromJson(Map<String, dynamic> json) =>
      _$TerfinIssueCommentFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinIssueCommentToJson(this);
}

@JsonSerializable()
class TerfinIssueCounts {
  final int total;
  final int video;
  final int audio;
  final int subtitles;
  final int others;
  final int open;
  final int closed;

  const TerfinIssueCounts({
    this.total = 0,
    this.video = 0,
    this.audio = 0,
    this.subtitles = 0,
    this.others = 0,
    this.open = 0,
    this.closed = 0,
  });

  factory TerfinIssueCounts.fromJson(Map<String, dynamic> json) =>
      _$TerfinIssueCountsFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinIssueCountsToJson(this);
}

@JsonSerializable()
class TerfinIssueListResponse {
  final TerfinPageInfo? pageInfo;
  final List<TerfinIssue> results;

  const TerfinIssueListResponse({this.pageInfo, this.results = const []});

  factory TerfinIssueListResponse.fromJson(Map<String, dynamic> json) =>
      _$TerfinIssueListResponseFromJson(json);

  Map<String, dynamic> toJson() => _$TerfinIssueListResponseToJson(this);
}

/// One language from terfin's languages endpoint. Parsed by hand since the
/// endpoint's field names come straight from TMDB.
class TerfinLanguage {
  final String code;
  final String name;

  const TerfinLanguage({required this.code, required this.name});

  factory TerfinLanguage.fromJson(Map<String, dynamic> json) {
    final code = json['iso_639_1']?.toString() ?? '';
    final english = json['english_name']?.toString() ?? '';
    final native = json['name']?.toString() ?? '';
    return TerfinLanguage(
      code: code,
      name: english.isNotEmpty ? english : (native.isNotEmpty ? native : code),
    );
  }
}
