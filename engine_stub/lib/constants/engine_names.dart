// The open engine stub's copy of the private engine's public model, with the
// wire conversions it has no use for removed. Keep it in step with the engine:
// scripts/check_engine_stub.sh fails when the app uses something it lacks.

enum EngineNames {
  xray,
  outline,
  warp,

  /// Several hops in a row, configured in Scratchpad.
  chain,
}
