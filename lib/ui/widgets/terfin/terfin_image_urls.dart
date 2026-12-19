/// TMDB image bases for the artwork Terfin hands back as bare paths. The widths
/// are picked per slot, so a poster never downloads at backdrop size.
const terfinPosterBase = 'https://image.tmdb.org/t/p/w342';
const terfinBackdropBase = 'https://image.tmdb.org/t/p/w1280';
const terfinProfileBase = 'https://image.tmdb.org/t/p/w185';

/// Portrait size for slots that show a person at card size (200 to 355px
/// wide), where w185 would upscale.
const terfinProfileLargeBase = 'https://image.tmdb.org/t/p/w500';

/// Poster size for the larger cards, where w342 upscales visibly.
const terfinPosterLargeBase = 'https://image.tmdb.org/t/p/w500';

/// Backdrop size for slots that show one inside a card rather than behind the
/// whole page, where w1280 is far more than the space needs.
const terfinBackdropSmallBase = 'https://image.tmdb.org/t/p/w780';

/// Streaming service logos, which never show bigger than a small tile.
const terfinLogoBase = 'https://image.tmdb.org/t/p/w92';
