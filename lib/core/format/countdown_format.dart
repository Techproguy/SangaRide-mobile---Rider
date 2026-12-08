String formatCountdown(Duration left) {
  final safe = left.isNegative ? Duration.zero : left;
  final hours = safe.inHours;
  final minutes = safe.inMinutes % Duration.minutesPerHour;
  final seconds = (safe.inSeconds % Duration.secondsPerMinute).toString().padLeft(2, '0');
  if (hours > 0) return '$hours:${minutes.toString().padLeft(2, '0')}:$seconds';
  return '$minutes:$seconds';
}
