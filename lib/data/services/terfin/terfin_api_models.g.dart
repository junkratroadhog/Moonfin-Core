// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'terfin_api_models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

TerfinRequest _$TerfinRequestFromJson(Map<String, dynamic> json) =>
    TerfinRequest(
      id: (json['id'] as num).toInt(),
      status: (json['status'] as num).toInt(),
      createdAt: json['createdAt'] as String?,
      updatedAt: json['updatedAt'] as String?,
      type: json['type'] as String,
      media: json['media'] == null
          ? null
          : TerfinMedia.fromJson(json['media'] as Map<String, dynamic>),
      requestedBy: json['requestedBy'] == null
          ? null
          : TerfinUser.fromJson(json['requestedBy'] as Map<String, dynamic>),
      modifiedBy: json['modifiedBy'] == null
          ? null
          : TerfinUser.fromJson(json['modifiedBy'] as Map<String, dynamic>),
      seasonCount: (json['seasonCount'] as num?)?.toInt(),
      externalId: json['externalId'] as String?,
      is4k: json['is4k'] as bool? ?? false,
      seasons: (json['seasons'] as List<dynamic>?)
          ?.map((e) => TerfinSeasonRequest.fromJson(e as Map<String, dynamic>))
          .toList(),
    );

Map<String, dynamic> _$TerfinRequestToJson(TerfinRequest instance) =>
    <String, dynamic>{
      'id': instance.id,
      'status': instance.status,
      'createdAt': instance.createdAt,
      'updatedAt': instance.updatedAt,
      'type': instance.type,
      'media': instance.media,
      'requestedBy': instance.requestedBy,
      'modifiedBy': instance.modifiedBy,
      'seasonCount': instance.seasonCount,
      'externalId': instance.externalId,
      'is4k': instance.is4k,
      'seasons': instance.seasons,
    };

TerfinSeasonRequest _$TerfinSeasonRequestFromJson(Map<String, dynamic> json) =>
    TerfinSeasonRequest(
      id: (json['id'] as num).toInt(),
      seasonNumber: (json['seasonNumber'] as num).toInt(),
      status: (json['status'] as num).toInt(),
      createdAt: json['createdAt'] as String?,
      updatedAt: json['updatedAt'] as String?,
    );

Map<String, dynamic> _$TerfinSeasonRequestToJson(
  TerfinSeasonRequest instance,
) => <String, dynamic>{
  'id': instance.id,
  'seasonNumber': instance.seasonNumber,
  'status': instance.status,
  'createdAt': instance.createdAt,
  'updatedAt': instance.updatedAt,
};

TerfinMedia _$TerfinMediaFromJson(Map<String, dynamic> json) => TerfinMedia(
  id: (json['id'] as num).toInt(),
  mediaType: json['mediaType'] as String?,
  tmdbId: (json['tmdbId'] as num?)?.toInt(),
  tvdbId: (json['tvdbId'] as num?)?.toInt(),
  imdbId: json['imdbId'] as String?,
  status: (json['status'] as num?)?.toInt(),
  status4k: (json['status4k'] as num?)?.toInt(),
  downloadStatus: (json['downloadStatus'] as List<dynamic>?)
      ?.map((e) => TerfinDownloadingItem.fromJson(e as Map<String, dynamic>))
      .toList(),
  downloadStatus4k: (json['downloadStatus4k'] as List<dynamic>?)
      ?.map((e) => TerfinDownloadingItem.fromJson(e as Map<String, dynamic>))
      .toList(),
  mediaAddedAt: json['mediaAddedAt'] as String?,
  serviceId: (json['serviceId'] as num?)?.toInt(),
  serviceId4k: (json['serviceId4k'] as num?)?.toInt(),
  externalServiceId: (json['externalServiceId'] as num?)?.toInt(),
  externalServiceId4k: (json['externalServiceId4k'] as num?)?.toInt(),
  externalServiceSlug: json['externalServiceSlug'] as String?,
  externalServiceSlug4k: json['externalServiceSlug4k'] as String?,
  ratingKey: json['ratingKey'] as String?,
  ratingKey4k: json['ratingKey4k'] as String?,
  title: json['title'] as String?,
  name: json['name'] as String?,
  posterPath: json['posterPath'] as String?,
  backdropPath: json['backdropPath'] as String?,
  overview: json['overview'] as String?,
  releaseDate: json['releaseDate'] as String?,
  firstAirDate: json['firstAirDate'] as String?,
  originalLanguage: json['originalLanguage'] as String?,
  genreIds: (json['genreIds'] as List<dynamic>?)
      ?.map((e) => (e as num).toInt())
      .toList(),
  voteAverage: (json['voteAverage'] as num?)?.toDouble(),
  externalIds: json['externalIds'] == null
      ? null
      : TerfinExternalIds.fromJson(json['externalIds'] as Map<String, dynamic>),
  requestList: (json['requests'] as List<dynamic>?)
      ?.map((e) => TerfinRequest.fromJson(e as Map<String, dynamic>))
      .toList(),
);

Map<String, dynamic> _$TerfinMediaToJson(TerfinMedia instance) =>
    <String, dynamic>{
      'id': instance.id,
      'mediaType': instance.mediaType,
      'tmdbId': instance.tmdbId,
      'tvdbId': instance.tvdbId,
      'imdbId': instance.imdbId,
      'status': instance.status,
      'status4k': instance.status4k,
      'downloadStatus': instance.downloadStatus,
      'downloadStatus4k': instance.downloadStatus4k,
      'mediaAddedAt': instance.mediaAddedAt,
      'serviceId': instance.serviceId,
      'serviceId4k': instance.serviceId4k,
      'externalServiceId': instance.externalServiceId,
      'externalServiceId4k': instance.externalServiceId4k,
      'externalServiceSlug': instance.externalServiceSlug,
      'externalServiceSlug4k': instance.externalServiceSlug4k,
      'ratingKey': instance.ratingKey,
      'ratingKey4k': instance.ratingKey4k,
      'title': instance.title,
      'name': instance.name,
      'posterPath': instance.posterPath,
      'backdropPath': instance.backdropPath,
      'overview': instance.overview,
      'releaseDate': instance.releaseDate,
      'firstAirDate': instance.firstAirDate,
      'originalLanguage': instance.originalLanguage,
      'genreIds': instance.genreIds,
      'voteAverage': instance.voteAverage,
      'externalIds': instance.externalIds,
      'requests': instance.requestList,
    };

TerfinDownloadingItem _$TerfinDownloadingItemFromJson(
  Map<String, dynamic> json,
) => TerfinDownloadingItem(
  size: (json['size'] as num?)?.toInt(),
  sizeLeft: (json['sizeLeft'] as num?)?.toInt(),
  downloadId: json['downloadId'] as String?,
);

Map<String, dynamic> _$TerfinDownloadingItemToJson(
  TerfinDownloadingItem instance,
) => <String, dynamic>{
  'size': instance.size,
  'sizeLeft': instance.sizeLeft,
  'downloadId': instance.downloadId,
};

TerfinExternalIds _$TerfinExternalIdsFromJson(Map<String, dynamic> json) =>
    TerfinExternalIds(
      tvdbId: (json['tvdbId'] as num?)?.toInt(),
      tmdbId: (json['tmdbId'] as num?)?.toInt(),
      imdbId: json['imdbId'] as String?,
    );

Map<String, dynamic> _$TerfinExternalIdsToJson(TerfinExternalIds instance) =>
    <String, dynamic>{
      'tvdbId': instance.tvdbId,
      'tmdbId': instance.tmdbId,
      'imdbId': instance.imdbId,
    };

TerfinUser _$TerfinUserFromJson(Map<String, dynamic> json) => TerfinUser(
  id: (json['id'] as num).toInt(),
  displayName: json['displayName'] as String?,
  username: json['username'] as String?,
  email: json['email'] as String?,
  avatar: json['avatar'] as String?,
  apiKey: json['apiKey'] as String?,
  permissions: (json['permissions'] as num?)?.toInt(),
  streamingRegion: _readUserSetting(json, 'streamingRegion') as String?,
);

Map<String, dynamic> _$TerfinUserToJson(TerfinUser instance) =>
    <String, dynamic>{
      'id': instance.id,
      'displayName': instance.displayName,
      'username': instance.username,
      'email': instance.email,
      'avatar': instance.avatar,
      'apiKey': instance.apiKey,
      'permissions': instance.permissions,
      'streamingRegion': instance.streamingRegion,
    };

TerfinDiscoverPage _$TerfinDiscoverPageFromJson(Map<String, dynamic> json) =>
    TerfinDiscoverPage(
      results:
          (json['results'] as List<dynamic>?)
              ?.map(
                (e) => TerfinDiscoverItem.fromJson(e as Map<String, dynamic>),
              )
              .toList() ??
          const [],
      totalPages: (json['totalPages'] as num?)?.toInt() ?? 0,
      totalResults: (json['totalResults'] as num?)?.toInt() ?? 0,
      page: (json['page'] as num?)?.toInt() ?? 1,
    );

Map<String, dynamic> _$TerfinDiscoverPageToJson(TerfinDiscoverPage instance) =>
    <String, dynamic>{
      'results': instance.results,
      'totalPages': instance.totalPages,
      'totalResults': instance.totalResults,
      'page': instance.page,
    };

TerfinDiscoverItem _$TerfinDiscoverItemFromJson(Map<String, dynamic> json) =>
    TerfinDiscoverItem(
      id: (json['id'] as num).toInt(),
      mediaType: json['mediaType'] as String?,
      title: json['title'] as String?,
      name: json['name'] as String?,
      originalTitle: json['originalTitle'] as String?,
      originalName: json['originalName'] as String?,
      posterPath: json['posterPath'] as String?,
      backdropPath: json['backdropPath'] as String?,
      overview: json['overview'] as String?,
      releaseDate: json['releaseDate'] as String?,
      firstAirDate: json['firstAirDate'] as String?,
      originalLanguage: json['originalLanguage'] as String?,
      genreIds:
          (json['genreIds'] as List<dynamic>?)
              ?.map((e) => (e as num).toInt())
              .toList() ??
          const [],
      voteAverage: (json['voteAverage'] as num?)?.toDouble(),
      voteCount: (json['voteCount'] as num?)?.toInt(),
      popularity: (json['popularity'] as num?)?.toDouble(),
      adult: json['adult'] as bool? ?? false,
      mediaInfo: json['mediaInfo'] == null
          ? null
          : TerfinMediaInfo.fromJson(json['mediaInfo'] as Map<String, dynamic>),
      character: json['character'] as String?,
      job: json['job'] as String?,
      department: json['department'] as String?,
    );

Map<String, dynamic> _$TerfinDiscoverItemToJson(TerfinDiscoverItem instance) =>
    <String, dynamic>{
      'id': instance.id,
      'mediaType': instance.mediaType,
      'title': instance.title,
      'name': instance.name,
      'originalTitle': instance.originalTitle,
      'originalName': instance.originalName,
      'posterPath': instance.posterPath,
      'backdropPath': instance.backdropPath,
      'overview': instance.overview,
      'releaseDate': instance.releaseDate,
      'firstAirDate': instance.firstAirDate,
      'originalLanguage': instance.originalLanguage,
      'genreIds': instance.genreIds,
      'voteAverage': instance.voteAverage,
      'voteCount': instance.voteCount,
      'popularity': instance.popularity,
      'adult': instance.adult,
      'mediaInfo': instance.mediaInfo,
      'character': instance.character,
      'job': instance.job,
      'department': instance.department,
    };

TerfinMovieDetails _$TerfinMovieDetailsFromJson(
  Map<String, dynamic> json,
) => TerfinMovieDetails(
  id: (json['id'] as num).toInt(),
  mediaType: json['mediaType'] as String? ?? 'movie',
  title: json['title'] as String,
  tagline: json['tagline'] as String?,
  posterPath: json['posterPath'] as String?,
  backdropPath: json['backdropPath'] as String?,
  overview: json['overview'] as String?,
  releaseDate: json['releaseDate'] as String?,
  status: json['status'] as String?,
  runtime: (json['runtime'] as num?)?.toInt(),
  budget: (json['budget'] as num?)?.toInt(),
  revenue: (json['revenue'] as num?)?.toInt(),
  voteAverage: (json['voteAverage'] as num?)?.toDouble(),
  voteCount: (json['voteCount'] as num?)?.toInt(),
  popularity: (json['popularity'] as num?)?.toDouble(),
  genres:
      (json['genres'] as List<dynamic>?)
          ?.map((e) => TerfinGenre.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  credits: json['credits'] == null
      ? null
      : TerfinCredits.fromJson(json['credits'] as Map<String, dynamic>),
  externalIds: json['externalIds'] == null
      ? null
      : TerfinExternalIds.fromJson(json['externalIds'] as Map<String, dynamic>),
  mediaInfo: json['mediaInfo'] == null
      ? null
      : TerfinMediaInfo.fromJson(json['mediaInfo'] as Map<String, dynamic>),
  keywords:
      (json['keywords'] as List<dynamic>?)
          ?.map((e) => TerfinKeyword.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  relatedVideos:
      (json['relatedVideos'] as List<dynamic>?)
          ?.map((e) => TerfinVideo.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  collection: json['collection'] == null
      ? null
      : TerfinCollectionRef.fromJson(
          json['collection'] as Map<String, dynamic>,
        ),
  watchProviders:
      (json['watchProviders'] as List<dynamic>?)
          ?.map((e) => TerfinWatchRegion.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
);

Map<String, dynamic> _$TerfinMovieDetailsToJson(TerfinMovieDetails instance) =>
    <String, dynamic>{
      'id': instance.id,
      'mediaType': instance.mediaType,
      'title': instance.title,
      'tagline': instance.tagline,
      'posterPath': instance.posterPath,
      'backdropPath': instance.backdropPath,
      'overview': instance.overview,
      'releaseDate': instance.releaseDate,
      'status': instance.status,
      'runtime': instance.runtime,
      'budget': instance.budget,
      'revenue': instance.revenue,
      'voteAverage': instance.voteAverage,
      'voteCount': instance.voteCount,
      'popularity': instance.popularity,
      'genres': instance.genres,
      'credits': instance.credits,
      'externalIds': instance.externalIds,
      'mediaInfo': instance.mediaInfo,
      'keywords': instance.keywords,
      'relatedVideos': instance.relatedVideos,
      'collection': instance.collection,
      'watchProviders': instance.watchProviders,
    };

TerfinTvDetails _$TerfinTvDetailsFromJson(
  Map<String, dynamic> json,
) => TerfinTvDetails(
  id: (json['id'] as num).toInt(),
  mediaType: json['mediaType'] as String? ?? 'tv',
  name: json['name'] as String?,
  title: json['title'] as String?,
  posterPath: json['posterPath'] as String?,
  backdropPath: json['backdropPath'] as String?,
  overview: json['overview'] as String?,
  tagline: json['tagline'] as String?,
  firstAirDate: json['firstAirDate'] as String?,
  lastAirDate: json['lastAirDate'] as String?,
  status: json['status'] as String?,
  numberOfSeasons: (json['numberOfSeasons'] as num?)?.toInt(),
  numberOfEpisodes: (json['numberOfEpisodes'] as num?)?.toInt(),
  voteAverage: (json['voteAverage'] as num?)?.toDouble(),
  voteCount: (json['voteCount'] as num?)?.toInt(),
  popularity: (json['popularity'] as num?)?.toDouble(),
  genres:
      (json['genres'] as List<dynamic>?)
          ?.map((e) => TerfinGenre.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  credits: json['credits'] == null
      ? null
      : TerfinCredits.fromJson(json['credits'] as Map<String, dynamic>),
  networks:
      (json['networks'] as List<dynamic>?)
          ?.map((e) => TerfinNetwork.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  externalIds: json['externalIds'] == null
      ? null
      : TerfinExternalIds.fromJson(json['externalIds'] as Map<String, dynamic>),
  mediaInfo: json['mediaInfo'] == null
      ? null
      : TerfinMediaInfo.fromJson(json['mediaInfo'] as Map<String, dynamic>),
  keywords:
      (json['keywords'] as List<dynamic>?)
          ?.map((e) => TerfinKeyword.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  relatedVideos:
      (json['relatedVideos'] as List<dynamic>?)
          ?.map((e) => TerfinVideo.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  seasons:
      (json['seasons'] as List<dynamic>?)
          ?.map((e) => TerfinSeason.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  watchProviders:
      (json['watchProviders'] as List<dynamic>?)
          ?.map((e) => TerfinWatchRegion.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
);

Map<String, dynamic> _$TerfinTvDetailsToJson(TerfinTvDetails instance) =>
    <String, dynamic>{
      'id': instance.id,
      'mediaType': instance.mediaType,
      'name': instance.name,
      'title': instance.title,
      'posterPath': instance.posterPath,
      'backdropPath': instance.backdropPath,
      'overview': instance.overview,
      'tagline': instance.tagline,
      'firstAirDate': instance.firstAirDate,
      'lastAirDate': instance.lastAirDate,
      'status': instance.status,
      'numberOfSeasons': instance.numberOfSeasons,
      'numberOfEpisodes': instance.numberOfEpisodes,
      'voteAverage': instance.voteAverage,
      'voteCount': instance.voteCount,
      'popularity': instance.popularity,
      'genres': instance.genres,
      'credits': instance.credits,
      'networks': instance.networks,
      'externalIds': instance.externalIds,
      'mediaInfo': instance.mediaInfo,
      'keywords': instance.keywords,
      'relatedVideos': instance.relatedVideos,
      'seasons': instance.seasons,
      'watchProviders': instance.watchProviders,
    };

TerfinGenre _$TerfinGenreFromJson(Map<String, dynamic> json) => TerfinGenre(
  id: (json['id'] as num).toInt(),
  name: json['name'] as String,
  backdrops:
      (json['backdrops'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      const [],
);

Map<String, dynamic> _$TerfinGenreToJson(TerfinGenre instance) =>
    <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'backdrops': instance.backdrops,
    };

TerfinNetwork _$TerfinNetworkFromJson(Map<String, dynamic> json) =>
    TerfinNetwork(
      id: (json['id'] as num).toInt(),
      name: json['name'] as String,
      logoPath: json['logoPath'] as String?,
      originCountry: json['originCountry'] as String?,
    );

Map<String, dynamic> _$TerfinNetworkToJson(TerfinNetwork instance) =>
    <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'logoPath': instance.logoPath,
      'originCountry': instance.originCountry,
    };

TerfinStudio _$TerfinStudioFromJson(Map<String, dynamic> json) => TerfinStudio(
  id: (json['id'] as num).toInt(),
  name: json['name'] as String,
  logoPath: json['logoPath'] as String?,
);

Map<String, dynamic> _$TerfinStudioToJson(TerfinStudio instance) =>
    <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'logoPath': instance.logoPath,
    };

TerfinWatchRegion _$TerfinWatchRegionFromJson(Map<String, dynamic> json) =>
    TerfinWatchRegion(
      region: json['iso_3166_1'] as String,
      flatrate:
          (json['flatrate'] as List<dynamic>?)
              ?.map(
                (e) => TerfinWatchProvider.fromJson(e as Map<String, dynamic>),
              )
              .toList() ??
          const [],
    );

Map<String, dynamic> _$TerfinWatchRegionToJson(TerfinWatchRegion instance) =>
    <String, dynamic>{
      'iso_3166_1': instance.region,
      'flatrate': instance.flatrate,
    };

TerfinWatchProvider _$TerfinWatchProviderFromJson(Map<String, dynamic> json) =>
    TerfinWatchProvider(
      id: (json['id'] as num).toInt(),
      name: json['name'] as String,
      logoPath: json['logoPath'] as String?,
    );

Map<String, dynamic> _$TerfinWatchProviderToJson(
  TerfinWatchProvider instance,
) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'logoPath': instance.logoPath,
};

TerfinKeyword _$TerfinKeywordFromJson(Map<String, dynamic> json) =>
    TerfinKeyword(
      id: (json['id'] as num).toInt(),
      name: json['name'] as String,
    );

Map<String, dynamic> _$TerfinKeywordToJson(TerfinKeyword instance) =>
    <String, dynamic>{'id': instance.id, 'name': instance.name};

TerfinVideo _$TerfinVideoFromJson(Map<String, dynamic> json) => TerfinVideo(
  url: json['url'] as String?,
  key: json['key'] as String?,
  name: json['name'] as String?,
  size: (json['size'] as num?)?.toInt(),
  type: json['type'] as String?,
  site: json['site'] as String?,
);

Map<String, dynamic> _$TerfinVideoToJson(TerfinVideo instance) =>
    <String, dynamic>{
      'url': instance.url,
      'key': instance.key,
      'name': instance.name,
      'size': instance.size,
      'type': instance.type,
      'site': instance.site,
    };

TerfinCredits _$TerfinCreditsFromJson(Map<String, dynamic> json) =>
    TerfinCredits(
      cast:
          (json['cast'] as List<dynamic>?)
              ?.map((e) => TerfinCastMember.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      crew:
          (json['crew'] as List<dynamic>?)
              ?.map((e) => TerfinCrewMember.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
    );

Map<String, dynamic> _$TerfinCreditsToJson(TerfinCredits instance) =>
    <String, dynamic>{'cast': instance.cast, 'crew': instance.crew};

TerfinCastMember _$TerfinCastMemberFromJson(Map<String, dynamic> json) =>
    TerfinCastMember(
      id: (json['id'] as num).toInt(),
      name: json['name'] as String,
      character: json['character'] as String?,
      profilePath: json['profilePath'] as String?,
      order: (json['order'] as num?)?.toInt(),
    );

Map<String, dynamic> _$TerfinCastMemberToJson(TerfinCastMember instance) =>
    <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'character': instance.character,
      'profilePath': instance.profilePath,
      'order': instance.order,
    };

TerfinCrewMember _$TerfinCrewMemberFromJson(Map<String, dynamic> json) =>
    TerfinCrewMember(
      id: (json['id'] as num).toInt(),
      name: json['name'] as String,
      department: json['department'] as String?,
      job: json['job'] as String?,
      profilePath: json['profilePath'] as String?,
    );

Map<String, dynamic> _$TerfinCrewMemberToJson(TerfinCrewMember instance) =>
    <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'department': instance.department,
      'job': instance.job,
      'profilePath': instance.profilePath,
    };

TerfinSeasonAvailability _$TerfinSeasonAvailabilityFromJson(
  Map<String, dynamic> json,
) => TerfinSeasonAvailability(
  seasonNumber: (json['seasonNumber'] as num).toInt(),
  status: (json['status'] as num?)?.toInt(),
  status4k: (json['status4k'] as num?)?.toInt(),
);

Map<String, dynamic> _$TerfinSeasonAvailabilityToJson(
  TerfinSeasonAvailability instance,
) => <String, dynamic>{
  'seasonNumber': instance.seasonNumber,
  'status': instance.status,
  'status4k': instance.status4k,
};

TerfinMediaInfo _$TerfinMediaInfoFromJson(
  Map<String, dynamic> json,
) => TerfinMediaInfo(
  id: (json['id'] as num?)?.toInt(),
  tmdbId: (json['tmdbId'] as num?)?.toInt(),
  tvdbId: (json['tvdbId'] as num?)?.toInt(),
  status: (json['status'] as num?)?.toInt(),
  status4k: (json['status4k'] as num?)?.toInt(),
  downloadStatus: (json['downloadStatus'] as List<dynamic>?)
      ?.map((e) => TerfinDownloadingItem.fromJson(e as Map<String, dynamic>))
      .toList(),
  downloadStatus4k: (json['downloadStatus4k'] as List<dynamic>?)
      ?.map((e) => TerfinDownloadingItem.fromJson(e as Map<String, dynamic>))
      .toList(),
  requests: (json['requests'] as List<dynamic>?)
      ?.map((e) => TerfinRequest.fromJson(e as Map<String, dynamic>))
      .toList(),
  seasons: (json['seasons'] as List<dynamic>?)
      ?.map((e) => TerfinSeasonAvailability.fromJson(e as Map<String, dynamic>))
      .toList(),
  jellyfinMediaId: json['jellyfinMediaId'] as String?,
  jellyfinMediaId4k: json['jellyfinMediaId4k'] as String?,
);

Map<String, dynamic> _$TerfinMediaInfoToJson(TerfinMediaInfo instance) =>
    <String, dynamic>{
      'id': instance.id,
      'tmdbId': instance.tmdbId,
      'tvdbId': instance.tvdbId,
      'status': instance.status,
      'status4k': instance.status4k,
      'downloadStatus': instance.downloadStatus,
      'downloadStatus4k': instance.downloadStatus4k,
      'requests': instance.requests,
      'seasons': instance.seasons,
      'jellyfinMediaId': instance.jellyfinMediaId,
      'jellyfinMediaId4k': instance.jellyfinMediaId4k,
    };

TerfinPersonDetails _$TerfinPersonDetailsFromJson(Map<String, dynamic> json) =>
    TerfinPersonDetails(
      id: (json['id'] as num).toInt(),
      name: json['name'] as String,
      biography: json['biography'] as String?,
      birthday: json['birthday'] as String?,
      deathday: json['deathday'] as String?,
      placeOfBirth: json['placeOfBirth'] as String?,
      profilePath: json['profilePath'] as String?,
      knownForDepartment: json['knownForDepartment'] as String?,
      popularity: (json['popularity'] as num?)?.toDouble(),
    );

Map<String, dynamic> _$TerfinPersonDetailsToJson(
  TerfinPersonDetails instance,
) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'biography': instance.biography,
  'birthday': instance.birthday,
  'deathday': instance.deathday,
  'placeOfBirth': instance.placeOfBirth,
  'profilePath': instance.profilePath,
  'knownForDepartment': instance.knownForDepartment,
  'popularity': instance.popularity,
};

TerfinPersonCombinedCredits _$TerfinPersonCombinedCreditsFromJson(
  Map<String, dynamic> json,
) => TerfinPersonCombinedCredits(
  cast:
      (json['cast'] as List<dynamic>?)
          ?.map((e) => TerfinDiscoverItem.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  crew:
      (json['crew'] as List<dynamic>?)
          ?.map((e) => TerfinDiscoverItem.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
);

Map<String, dynamic> _$TerfinPersonCombinedCreditsToJson(
  TerfinPersonCombinedCredits instance,
) => <String, dynamic>{'cast': instance.cast, 'crew': instance.crew};

TerfinPageInfo _$TerfinPageInfoFromJson(Map<String, dynamic> json) =>
    TerfinPageInfo(
      pages: (json['pages'] as num).toInt(),
      pageSize: (json['pageSize'] as num).toInt(),
      results: (json['results'] as num).toInt(),
      page: (json['page'] as num).toInt(),
    );

Map<String, dynamic> _$TerfinPageInfoToJson(TerfinPageInfo instance) =>
    <String, dynamic>{
      'pages': instance.pages,
      'pageSize': instance.pageSize,
      'results': instance.results,
      'page': instance.page,
    };

TerfinRequestListResponse _$TerfinRequestListResponseFromJson(
  Map<String, dynamic> json,
) => TerfinRequestListResponse(
  pageInfo: json['pageInfo'] == null
      ? null
      : TerfinPageInfo.fromJson(json['pageInfo'] as Map<String, dynamic>),
  results:
      (json['results'] as List<dynamic>?)
          ?.map((e) => TerfinRequest.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
);

Map<String, dynamic> _$TerfinRequestListResponseToJson(
  TerfinRequestListResponse instance,
) => <String, dynamic>{
  'pageInfo': instance.pageInfo,
  'results': instance.results,
};

TerfinCreateRequest _$TerfinCreateRequestFromJson(Map<String, dynamic> json) =>
    TerfinCreateRequest(
      mediaId: (json['mediaId'] as num).toInt(),
      mediaType: json['mediaType'] as String,
      seasons: _seasonsFromJson(json['seasons']),
      tvdbId: (json['tvdbId'] as num?)?.toInt(),
      imdbId: json['imdbId'] as String?,
      is4k: json['is4k'] as bool? ?? false,
      profileId: (json['profileId'] as num?)?.toInt(),
      rootFolderId: (json['rootFolderId'] as num?)?.toInt(),
      serverId: (json['serverId'] as num?)?.toInt(),
    );

Map<String, dynamic> _$TerfinCreateRequestToJson(
  TerfinCreateRequest instance,
) => <String, dynamic>{
  'mediaId': instance.mediaId,
  'mediaType': instance.mediaType,
  'seasons': _seasonsToJson(instance.seasons),
  'tvdbId': instance.tvdbId,
  'imdbId': instance.imdbId,
  'is4k': instance.is4k,
  'profileId': instance.profileId,
  'rootFolderId': instance.rootFolderId,
  'serverId': instance.serverId,
};

TerfinMainSettingsDto _$TerfinMainSettingsDtoFromJson(
  Map<String, dynamic> json,
) => TerfinMainSettingsDto(
  apiKey: json['apiKey'] as String,
  appLanguage: json['appLanguage'] as String?,
  applicationTitle: json['applicationTitle'] as String?,
  applicationUrl: json['applicationUrl'] as String?,
  hideAvailable: json['hideAvailable'] as bool?,
  partialRequestsEnabled: json['partialRequestsEnabled'] as bool?,
  localLogin: json['localLogin'] as bool?,
  mediaServerType: (json['mediaServerType'] as num?)?.toInt(),
  newPlexLogin: json['newPlexLogin'] as bool?,
  defaultPermissions: (json['defaultPermissions'] as num?)?.toInt(),
  enableSpecialEpisodes: json['enableSpecialEpisodes'] as bool?,
);

Map<String, dynamic> _$TerfinMainSettingsDtoToJson(
  TerfinMainSettingsDto instance,
) => <String, dynamic>{
  'apiKey': instance.apiKey,
  'appLanguage': instance.appLanguage,
  'applicationTitle': instance.applicationTitle,
  'applicationUrl': instance.applicationUrl,
  'hideAvailable': instance.hideAvailable,
  'partialRequestsEnabled': instance.partialRequestsEnabled,
  'localLogin': instance.localLogin,
  'mediaServerType': instance.mediaServerType,
  'newPlexLogin': instance.newPlexLogin,
  'defaultPermissions': instance.defaultPermissions,
  'enableSpecialEpisodes': instance.enableSpecialEpisodes,
};

TerfinStatusDto _$TerfinStatusDtoFromJson(Map<String, dynamic> json) =>
    TerfinStatusDto(
      appData: json['appData'] == null
          ? null
          : TerfinAppData.fromJson(json['appData'] as Map<String, dynamic>),
    );

Map<String, dynamic> _$TerfinStatusDtoToJson(TerfinStatusDto instance) =>
    <String, dynamic>{'appData': instance.appData};

TerfinAppData _$TerfinAppDataFromJson(Map<String, dynamic> json) =>
    TerfinAppData(
      version: json['version'] as String?,
      initialized: json['initialized'] as bool? ?? false,
    );

Map<String, dynamic> _$TerfinAppDataToJson(TerfinAppData instance) =>
    <String, dynamic>{
      'version': instance.version,
      'initialized': instance.initialized,
    };

TerfinRadarrSettings _$TerfinRadarrSettingsFromJson(
  Map<String, dynamic> json,
) => TerfinRadarrSettings(
  id: (json['id'] as num).toInt(),
  name: json['name'] as String,
  hostname: json['hostname'] as String,
  port: (json['port'] as num).toInt(),
  apiKey: json['apiKey'] as String,
  useSsl: json['useSsl'] as bool? ?? false,
  baseUrl: json['baseUrl'] as String?,
  activeProfileId: (json['activeProfileId'] as num).toInt(),
  activeProfileName: json['activeProfileName'] as String,
  activeDirectory: json['activeDirectory'] as String,
  activeAnimeProfileId: (json['activeAnimeProfileId'] as num?)?.toInt(),
  activeAnimeProfileName: json['activeAnimeProfileName'] as String?,
  activeAnimeDirectory: json['activeAnimeDirectory'] as String?,
  is4k: json['is4k'] as bool? ?? false,
  minimumAvailability: json['minimumAvailability'] as String,
  isDefault: json['isDefault'] as bool? ?? false,
  externalUrl: json['externalUrl'] as String?,
  syncEnabled: json['syncEnabled'] as bool? ?? false,
  preventSearch: json['preventSearch'] as bool? ?? false,
  tagRequests: json['tagRequests'] as bool? ?? false,
  tags:
      (json['tags'] as List<dynamic>?)
          ?.map((e) => (e as num).toInt())
          .toList() ??
      const [],
  profiles:
      (json['profiles'] as List<dynamic>?)
          ?.map((e) => TerfinQualityProfile.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  rootFolders:
      (json['rootFolders'] as List<dynamic>?)
          ?.map((e) => TerfinRootFolder.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
);

Map<String, dynamic> _$TerfinRadarrSettingsToJson(
  TerfinRadarrSettings instance,
) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'hostname': instance.hostname,
  'port': instance.port,
  'apiKey': instance.apiKey,
  'useSsl': instance.useSsl,
  'baseUrl': instance.baseUrl,
  'activeProfileId': instance.activeProfileId,
  'activeProfileName': instance.activeProfileName,
  'activeDirectory': instance.activeDirectory,
  'activeAnimeProfileId': instance.activeAnimeProfileId,
  'activeAnimeProfileName': instance.activeAnimeProfileName,
  'activeAnimeDirectory': instance.activeAnimeDirectory,
  'is4k': instance.is4k,
  'minimumAvailability': instance.minimumAvailability,
  'isDefault': instance.isDefault,
  'externalUrl': instance.externalUrl,
  'syncEnabled': instance.syncEnabled,
  'preventSearch': instance.preventSearch,
  'tagRequests': instance.tagRequests,
  'tags': instance.tags,
  'profiles': instance.profiles,
  'rootFolders': instance.rootFolders,
};

TerfinSonarrSettings _$TerfinSonarrSettingsFromJson(
  Map<String, dynamic> json,
) => TerfinSonarrSettings(
  id: (json['id'] as num).toInt(),
  name: json['name'] as String,
  hostname: json['hostname'] as String,
  port: (json['port'] as num).toInt(),
  apiKey: json['apiKey'] as String,
  useSsl: json['useSsl'] as bool? ?? false,
  baseUrl: json['baseUrl'] as String?,
  activeProfileId: (json['activeProfileId'] as num).toInt(),
  activeProfileName: json['activeProfileName'] as String,
  activeDirectory: json['activeDirectory'] as String,
  activeAnimeProfileId: (json['activeAnimeProfileId'] as num?)?.toInt(),
  activeAnimeProfileName: json['activeAnimeProfileName'] as String?,
  activeAnimeDirectory: json['activeAnimeDirectory'] as String?,
  activeLanguageProfileId: (json['activeLanguageProfileId'] as num?)?.toInt(),
  is4k: json['is4k'] as bool? ?? false,
  enableSeasonFolders: json['enableSeasonFolders'] as bool? ?? false,
  isDefault: json['isDefault'] as bool? ?? false,
  externalUrl: json['externalUrl'] as String?,
  syncEnabled: json['syncEnabled'] as bool? ?? false,
  preventSearch: json['preventSearch'] as bool? ?? false,
  tagRequests: json['tagRequests'] as bool? ?? false,
  tags:
      (json['tags'] as List<dynamic>?)
          ?.map((e) => (e as num).toInt())
          .toList() ??
      const [],
  profiles:
      (json['profiles'] as List<dynamic>?)
          ?.map((e) => TerfinQualityProfile.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  rootFolders:
      (json['rootFolders'] as List<dynamic>?)
          ?.map((e) => TerfinRootFolder.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
);

Map<String, dynamic> _$TerfinSonarrSettingsToJson(
  TerfinSonarrSettings instance,
) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'hostname': instance.hostname,
  'port': instance.port,
  'apiKey': instance.apiKey,
  'useSsl': instance.useSsl,
  'baseUrl': instance.baseUrl,
  'activeProfileId': instance.activeProfileId,
  'activeProfileName': instance.activeProfileName,
  'activeDirectory': instance.activeDirectory,
  'activeAnimeProfileId': instance.activeAnimeProfileId,
  'activeAnimeProfileName': instance.activeAnimeProfileName,
  'activeAnimeDirectory': instance.activeAnimeDirectory,
  'activeLanguageProfileId': instance.activeLanguageProfileId,
  'is4k': instance.is4k,
  'enableSeasonFolders': instance.enableSeasonFolders,
  'isDefault': instance.isDefault,
  'externalUrl': instance.externalUrl,
  'syncEnabled': instance.syncEnabled,
  'preventSearch': instance.preventSearch,
  'tagRequests': instance.tagRequests,
  'tags': instance.tags,
  'profiles': instance.profiles,
  'rootFolders': instance.rootFolders,
};

TerfinQualityProfile _$TerfinQualityProfileFromJson(
  Map<String, dynamic> json,
) => TerfinQualityProfile(
  id: (json['id'] as num).toInt(),
  name: json['name'] as String,
);

Map<String, dynamic> _$TerfinQualityProfileToJson(
  TerfinQualityProfile instance,
) => <String, dynamic>{'id': instance.id, 'name': instance.name};

TerfinRootFolder _$TerfinRootFolderFromJson(Map<String, dynamic> json) =>
    TerfinRootFolder(
      id: (json['id'] as num).toInt(),
      path: json['path'] as String,
      freeSpace: (json['freeSpace'] as num?)?.toInt(),
      totalSpace: (json['totalSpace'] as num?)?.toInt(),
    );

Map<String, dynamic> _$TerfinRootFolderToJson(TerfinRootFolder instance) =>
    <String, dynamic>{
      'id': instance.id,
      'path': instance.path,
      'freeSpace': instance.freeSpace,
      'totalSpace': instance.totalSpace,
    };

TerfinTag _$TerfinTagFromJson(Map<String, dynamic> json) =>
    TerfinTag(id: (json['id'] as num).toInt(), label: json['label'] as String);

Map<String, dynamic> _$TerfinTagToJson(TerfinTag instance) => <String, dynamic>{
  'id': instance.id,
  'label': instance.label,
};

TerfinServiceServer _$TerfinServiceServerFromJson(Map<String, dynamic> json) =>
    TerfinServiceServer(
      id: (json['id'] as num).toInt(),
      name: json['name'] as String,
      is4k: json['is4k'] as bool? ?? false,
      isDefault: json['isDefault'] as bool? ?? false,
      activeProfileId: (json['activeProfileId'] as num).toInt(),
      activeDirectory: json['activeDirectory'] as String,
      activeAnimeProfileId: (json['activeAnimeProfileId'] as num?)?.toInt(),
      activeAnimeDirectory: json['activeAnimeDirectory'] as String?,
      activeLanguageProfileId: (json['activeLanguageProfileId'] as num?)
          ?.toInt(),
      activeAnimeLanguageProfileId:
          (json['activeAnimeLanguageProfileId'] as num?)?.toInt(),
      activeTags:
          (json['activeTags'] as List<dynamic>?)
              ?.map((e) => (e as num).toInt())
              .toList() ??
          const [],
      activeAnimeTags: (json['activeAnimeTags'] as List<dynamic>?)
          ?.map((e) => (e as num).toInt())
          .toList(),
    );

Map<String, dynamic> _$TerfinServiceServerToJson(
  TerfinServiceServer instance,
) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'is4k': instance.is4k,
  'isDefault': instance.isDefault,
  'activeProfileId': instance.activeProfileId,
  'activeDirectory': instance.activeDirectory,
  'activeAnimeProfileId': instance.activeAnimeProfileId,
  'activeAnimeDirectory': instance.activeAnimeDirectory,
  'activeLanguageProfileId': instance.activeLanguageProfileId,
  'activeAnimeLanguageProfileId': instance.activeAnimeLanguageProfileId,
  'activeTags': instance.activeTags,
  'activeAnimeTags': instance.activeAnimeTags,
};

TerfinServiceServerDetails _$TerfinServiceServerDetailsFromJson(
  Map<String, dynamic> json,
) => TerfinServiceServerDetails(
  server: TerfinServiceServer.fromJson(json['server'] as Map<String, dynamic>),
  profiles:
      (json['profiles'] as List<dynamic>?)
          ?.map((e) => TerfinQualityProfile.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  rootFolders:
      (json['rootFolders'] as List<dynamic>?)
          ?.map((e) => TerfinRootFolder.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  languageProfiles: (json['languageProfiles'] as List<dynamic>?)
      ?.map((e) => TerfinLanguageProfile.fromJson(e as Map<String, dynamic>))
      .toList(),
  tags:
      (json['tags'] as List<dynamic>?)
          ?.map((e) => TerfinTag.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
);

Map<String, dynamic> _$TerfinServiceServerDetailsToJson(
  TerfinServiceServerDetails instance,
) => <String, dynamic>{
  'server': instance.server,
  'profiles': instance.profiles,
  'rootFolders': instance.rootFolders,
  'languageProfiles': instance.languageProfiles,
  'tags': instance.tags,
};

TerfinLanguageProfile _$TerfinLanguageProfileFromJson(
  Map<String, dynamic> json,
) => TerfinLanguageProfile(
  id: (json['id'] as num).toInt(),
  name: json['name'] as String,
);

Map<String, dynamic> _$TerfinLanguageProfileToJson(
  TerfinLanguageProfile instance,
) => <String, dynamic>{'id': instance.id, 'name': instance.name};

TerfinSeason _$TerfinSeasonFromJson(Map<String, dynamic> json) => TerfinSeason(
  id: (json['id'] as num?)?.toInt(),
  seasonNumber: (json['seasonNumber'] as num).toInt(),
  episodeCount: (json['episodeCount'] as num?)?.toInt(),
  name: json['name'] as String?,
  airDate: json['airDate'] as String?,
);

Map<String, dynamic> _$TerfinSeasonToJson(TerfinSeason instance) =>
    <String, dynamic>{
      'id': instance.id,
      'seasonNumber': instance.seasonNumber,
      'episodeCount': instance.episodeCount,
      'name': instance.name,
      'airDate': instance.airDate,
    };

TerfinRequestCounts _$TerfinRequestCountsFromJson(Map<String, dynamic> json) =>
    TerfinRequestCounts(
      total: (json['total'] as num?)?.toInt() ?? 0,
      movie: (json['movie'] as num?)?.toInt() ?? 0,
      tv: (json['tv'] as num?)?.toInt() ?? 0,
      pending: (json['pending'] as num?)?.toInt() ?? 0,
      approved: (json['approved'] as num?)?.toInt() ?? 0,
      declined: (json['declined'] as num?)?.toInt() ?? 0,
      processing: (json['processing'] as num?)?.toInt() ?? 0,
      available: (json['available'] as num?)?.toInt() ?? 0,
      completed: (json['completed'] as num?)?.toInt() ?? 0,
    );

Map<String, dynamic> _$TerfinRequestCountsToJson(
  TerfinRequestCounts instance,
) => <String, dynamic>{
  'total': instance.total,
  'movie': instance.movie,
  'tv': instance.tv,
  'pending': instance.pending,
  'approved': instance.approved,
  'declined': instance.declined,
  'processing': instance.processing,
  'available': instance.available,
  'completed': instance.completed,
};

TerfinQuotaDetail _$TerfinQuotaDetailFromJson(Map<String, dynamic> json) =>
    TerfinQuotaDetail(
      days: (json['days'] as num?)?.toInt(),
      limit: (json['limit'] as num?)?.toInt(),
      used: (json['used'] as num?)?.toInt() ?? 0,
      remaining: (json['remaining'] as num?)?.toInt(),
      restricted: json['restricted'] as bool? ?? false,
    );

Map<String, dynamic> _$TerfinQuotaDetailToJson(TerfinQuotaDetail instance) =>
    <String, dynamic>{
      'days': instance.days,
      'limit': instance.limit,
      'used': instance.used,
      'remaining': instance.remaining,
      'restricted': instance.restricted,
    };

TerfinQuota _$TerfinQuotaFromJson(Map<String, dynamic> json) => TerfinQuota(
  movie: json['movie'] == null
      ? null
      : TerfinQuotaDetail.fromJson(json['movie'] as Map<String, dynamic>),
  tv: json['tv'] == null
      ? null
      : TerfinQuotaDetail.fromJson(json['tv'] as Map<String, dynamic>),
);

Map<String, dynamic> _$TerfinQuotaToJson(TerfinQuota instance) =>
    <String, dynamic>{'movie': instance.movie, 'tv': instance.tv};

TerfinCollectionRef _$TerfinCollectionRefFromJson(Map<String, dynamic> json) =>
    TerfinCollectionRef(
      id: (json['id'] as num).toInt(),
      name: json['name'] as String?,
      posterPath: json['posterPath'] as String?,
      backdropPath: json['backdropPath'] as String?,
    );

Map<String, dynamic> _$TerfinCollectionRefToJson(
  TerfinCollectionRef instance,
) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'posterPath': instance.posterPath,
  'backdropPath': instance.backdropPath,
};

TerfinCollection _$TerfinCollectionFromJson(Map<String, dynamic> json) =>
    TerfinCollection(
      id: (json['id'] as num).toInt(),
      name: json['name'] as String?,
      overview: json['overview'] as String?,
      posterPath: json['posterPath'] as String?,
      backdropPath: json['backdropPath'] as String?,
      parts:
          (json['parts'] as List<dynamic>?)
              ?.map(
                (e) => TerfinDiscoverItem.fromJson(e as Map<String, dynamic>),
              )
              .toList() ??
          const [],
    );

Map<String, dynamic> _$TerfinCollectionToJson(TerfinCollection instance) =>
    <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'overview': instance.overview,
      'posterPath': instance.posterPath,
      'backdropPath': instance.backdropPath,
      'parts': instance.parts,
    };

TerfinIssue _$TerfinIssueFromJson(Map<String, dynamic> json) => TerfinIssue(
  id: (json['id'] as num).toInt(),
  issueType: (json['issueType'] as num).toInt(),
  status: (json['status'] as num).toInt(),
  problemSeason: (json['problemSeason'] as num?)?.toInt() ?? 0,
  problemEpisode: (json['problemEpisode'] as num?)?.toInt() ?? 0,
  media: json['media'] == null
      ? null
      : TerfinMedia.fromJson(json['media'] as Map<String, dynamic>),
  createdBy: json['createdBy'] == null
      ? null
      : TerfinUser.fromJson(json['createdBy'] as Map<String, dynamic>),
  modifiedBy: json['modifiedBy'] == null
      ? null
      : TerfinUser.fromJson(json['modifiedBy'] as Map<String, dynamic>),
  comments:
      (json['comments'] as List<dynamic>?)
          ?.map((e) => TerfinIssueComment.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  createdAt: json['createdAt'] as String?,
  updatedAt: json['updatedAt'] as String?,
);

Map<String, dynamic> _$TerfinIssueToJson(TerfinIssue instance) =>
    <String, dynamic>{
      'id': instance.id,
      'issueType': instance.issueType,
      'status': instance.status,
      'problemSeason': instance.problemSeason,
      'problemEpisode': instance.problemEpisode,
      'media': instance.media,
      'createdBy': instance.createdBy,
      'modifiedBy': instance.modifiedBy,
      'comments': instance.comments,
      'createdAt': instance.createdAt,
      'updatedAt': instance.updatedAt,
    };

TerfinIssueComment _$TerfinIssueCommentFromJson(Map<String, dynamic> json) =>
    TerfinIssueComment(
      id: (json['id'] as num).toInt(),
      user: json['user'] == null
          ? null
          : TerfinUser.fromJson(json['user'] as Map<String, dynamic>),
      message: json['message'] as String?,
      createdAt: json['createdAt'] as String?,
      updatedAt: json['updatedAt'] as String?,
    );

Map<String, dynamic> _$TerfinIssueCommentToJson(TerfinIssueComment instance) =>
    <String, dynamic>{
      'id': instance.id,
      'user': instance.user,
      'message': instance.message,
      'createdAt': instance.createdAt,
      'updatedAt': instance.updatedAt,
    };

TerfinIssueCounts _$TerfinIssueCountsFromJson(Map<String, dynamic> json) =>
    TerfinIssueCounts(
      total: (json['total'] as num?)?.toInt() ?? 0,
      video: (json['video'] as num?)?.toInt() ?? 0,
      audio: (json['audio'] as num?)?.toInt() ?? 0,
      subtitles: (json['subtitles'] as num?)?.toInt() ?? 0,
      others: (json['others'] as num?)?.toInt() ?? 0,
      open: (json['open'] as num?)?.toInt() ?? 0,
      closed: (json['closed'] as num?)?.toInt() ?? 0,
    );

Map<String, dynamic> _$TerfinIssueCountsToJson(TerfinIssueCounts instance) =>
    <String, dynamic>{
      'total': instance.total,
      'video': instance.video,
      'audio': instance.audio,
      'subtitles': instance.subtitles,
      'others': instance.others,
      'open': instance.open,
      'closed': instance.closed,
    };

TerfinIssueListResponse _$TerfinIssueListResponseFromJson(
  Map<String, dynamic> json,
) => TerfinIssueListResponse(
  pageInfo: json['pageInfo'] == null
      ? null
      : TerfinPageInfo.fromJson(json['pageInfo'] as Map<String, dynamic>),
  results:
      (json['results'] as List<dynamic>?)
          ?.map((e) => TerfinIssue.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
);

Map<String, dynamic> _$TerfinIssueListResponseToJson(
  TerfinIssueListResponse instance,
) => <String, dynamic>{
  'pageInfo': instance.pageInfo,
  'results': instance.results,
};
