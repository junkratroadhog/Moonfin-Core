# Dev-container image with the EXACT Flutter the project needs.
# cirruslabs only publishes :stable (currently 3.44) / :beta, and no :3.47.9 tag — but the project's
# pubspec requires flutter >= 3.47.0 (the server runs 3.47.9). So we install that pinned SDK straight
# from Flutter's git (the official distribution method) on a slim Debian base. Web-only: no Android SDK.
FROM debian:bookworm-slim

ARG FLUTTER_VERSION=3.47.9
ENV FLUTTER_HOME=/opt/flutter \
    DEBIAN_FRONTEND=noninteractive
ENV PATH=$FLUTTER_HOME/bin:$FLUTTER_HOME/bin/cache/dart-sdk/bin:$PATH

RUN apt-get update && apt-get install -y --no-install-recommends \
      git curl ca-certificates unzip xz-utils zip \
    && rm -rf /var/lib/apt/lists/*

# Pinned stable tag; precache the web engine + warm the Dart SDK so the first `flutter run` is quick.
RUN git clone --depth 1 --branch "$FLUTTER_VERSION" https://github.com/flutter/flutter.git "$FLUTTER_HOME" \
    && git config --global --add safe.directory "$FLUTTER_HOME" \
    && flutter config --enable-web --no-analytics \
    && flutter precache --web \
    && flutter --version
