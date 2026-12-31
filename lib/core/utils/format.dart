String _twoDigits(int value) => value.toString().padLeft(2, '0');

/// Local date and time for the debug panel, e.g. 2026-12-31 10:08:23.
String formatLocalDateTime(DateTime value) {
  final local = value.toLocal();
  return '${local.year}-${_twoDigits(local.month)}-${_twoDigits(local.day)} '
      '${_twoDigits(local.hour)}:${_twoDigits(local.minute)}:'
      '${_twoDigits(local.second)}';
}

/// Local clock time for the compact map/status panel.
String formatLocalClock(DateTime value) {
  final local = value.toLocal();
  return '${_twoDigits(local.hour)}:${_twoDigits(local.minute)}:'
      '${_twoDigits(local.second)}';
}
