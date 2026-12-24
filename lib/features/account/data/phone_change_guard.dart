/// In-memory UX guard; server authorization must not rely on this state.
final class PhoneChangeGuard {
  PhoneChangeGuard({required this.currentSession, DateTime Function()? now})
    : _now = now ?? DateTime.now;
  final String? Function() currentSession;
  final DateTime Function() _now;
  int _generation = 0;
  String? _session;
  DateTime? _started;
  bool _verified = false;
  String? _pending;

  void reset() {
    _generation++;
    _session = null;
    _started = null;
    _verified = false;
    _pending = null;
  }

  int? startReauthentication() {
    reset();
    _session = currentSession();
    if (_session == null) return null;
    _started = _now();
    return _generation;
  }

  bool _valid() {
    final started = _started;
    if (_session == null ||
        currentSession() != _session ||
        started == null ||
        _now().isBefore(started) ||
        _now().difference(started) >= const Duration(minutes: 10)) {
      reset();
      return false;
    }
    return true;
  }

  bool finishReauthentication(int generation, {required bool matchesUser}) {
    if (!canVerifyReauthentication(generation) || !matchesUser) return false;
    _verified = true;
    return true;
  }

  bool canVerifyReauthentication(int generation) =>
      generation == _generation && _valid();

  bool beginChange(String phone) {
    if (!_valid() || !_verified || phone.isEmpty) return false;
    _pending = phone;
    return true;
  }

  void clearPending() => _pending = null;

  bool canVerify(String phone) => _valid() && _verified && _pending == phone;
}
