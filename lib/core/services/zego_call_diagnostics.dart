/// Short diagnostic code for a Zego SDK error, safe to store in Firestore.
///
/// The kit reports a generic [code] and buries the real ZIM code (for example
/// 6000016, monthly user limit reached) inside [message] next to the user's id
/// and name, so only the numeric code is ever kept.
String zegoErrorReason({required int code, required String message}) {
  final zimCode = RegExp(
    r'PlatformException\((\d+)',
  ).firstMatch(message)?.group(1);
  return zimCode != null ? 'zim_$zimCode' : 'uikit_$code';
}

/// Call id shared by both participants, unique per attempt.
String generateZegoCallId(String userId1, String userId2) {
  final sortedIds = [userId1, userId2]..sort();
  return 'call_${sortedIds[0].hashCode.abs()}_${sortedIds[1].hashCode.abs()}_${DateTime.now().millisecondsSinceEpoch}';
}

/// Zego silently refuses to start with an empty user name, so fall back to the id.
String normalizeZegoUserName(String? rawName, String fallbackUserId) {
  final trimmed = rawName?.trim() ?? '';
  if (trimmed.isNotEmpty) return trimmed;
  return fallbackUserId.trim();
}
