import 'dart:convert';

import 'preference_constants.dart';

class TerfinRowConfig {
  final SeerrRowType type;
  final bool enabled;
  final int order;

  const TerfinRowConfig({
    required this.type,
    this.enabled = true,
    this.order = 0,
  });

  factory TerfinRowConfig.fromJson(Map<String, dynamic> json) {
    final typeName = json['type'] as String? ?? 'trending';
    return TerfinRowConfig(
      type: SeerrRowType.fromSerialized(typeName),
      enabled: json['enabled'] as bool? ?? true,
      order: json['order'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'type': type.serializedName,
        'enabled': enabled,
        'order': order,
      };

  TerfinRowConfig copyWith({
    SeerrRowType? type,
    bool? enabled,
    int? order,
  }) =>
      TerfinRowConfig(
        type: type ?? this.type,
        enabled: enabled ?? this.enabled,
        order: order ?? this.order,
      );

  static List<TerfinRowConfig> defaults() => [
        TerfinRowConfig(type: SeerrRowType.shortcuts, order: 0),
        TerfinRowConfig(type: SeerrRowType.recentRequests, order: 1),
        TerfinRowConfig(type: SeerrRowType.yourWatchlist, order: 2),
        TerfinRowConfig(type: SeerrRowType.recentlyAdded, order: 3),
        TerfinRowConfig(type: SeerrRowType.trending, order: 4),
        TerfinRowConfig(type: SeerrRowType.popularMovies, order: 5),
        TerfinRowConfig(type: SeerrRowType.movieGenres, order: 6),
        TerfinRowConfig(type: SeerrRowType.upcomingMovies, order: 7),
        TerfinRowConfig(type: SeerrRowType.studios, order: 8),
        TerfinRowConfig(type: SeerrRowType.popularSeries, order: 9),
        TerfinRowConfig(type: SeerrRowType.seriesGenres, order: 10),
        TerfinRowConfig(type: SeerrRowType.upcomingSeries, order: 11),
        TerfinRowConfig(type: SeerrRowType.networks, order: 12),
      ];

  static List<TerfinRowConfig> fromJsonString(String jsonString) {
    if (jsonString.isEmpty) return defaults();
    try {
      final list = jsonDecode(jsonString) as List;
      final parsed = list
          .map((e) => TerfinRowConfig.fromJson(e as Map<String, dynamic>))
          .toList();
      return _appendMissingDefaults(parsed);
    } catch (_) {
      return defaults();
    }
  }

  /// Adds any default rows missing from a user's saved config, like the
  /// watchlist row, so they show up without needing a reset. New rows go at
  /// the end to keep the user's existing order.
  static List<TerfinRowConfig> _appendMissingDefaults(
    List<TerfinRowConfig> parsed,
  ) {
    final present = parsed.map((c) => c.type).toSet();
    final merged = List<TerfinRowConfig>.of(parsed);
    var order = parsed.fold<int>(-1, (m, c) => c.order > m ? c.order : m) + 1;
    for (final def in defaults()) {
      if (!present.contains(def.type)) {
        merged.add(def.copyWith(order: order++));
      }
    }
    return merged;
  }

  static String toJsonString(List<TerfinRowConfig> configs) =>
      jsonEncode(configs.map((c) => c.toJson()).toList());
}
