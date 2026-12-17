/// Non-web stub. The web self-updater only ever runs under `kIsWeb`, so native
/// builds never call this — it exists purely so the conditional export compiles.
Future<void> reloadForWebUpdate() async {}
