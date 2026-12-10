import 'package:cloud_firestore/cloud_firestore.dart';

/// Pure helper computing the non-destructive Firestore update map when an
/// existing user signs in or relaunches the app (Spec 007 / FR-007-1).
///
/// Never overwrites a non-empty Firestore `name`, `avatar_url`, or `email`
/// with Firebase Auth provider defaults (such as Google/Apple profile values).
/// Only backfills missing, blank, or uncustomized placeholder fields.
Map<String, dynamic> buildExistingUserLoginPatch({
  required Map<String, dynamic>? existingData,
  required String? authEmail,
  required String? authDisplayName,
  required String? authPhotoUrl,
  Object? timestampValue,
}) {
  final data = existingData ?? const <String, dynamic>{};
  final isCustomized = data['profile_customized'] == true;

  bool isMissingOrBlank(Object? value) {
    if (value == null) return true;
    return value.toString().trim().isEmpty;
  }

  bool isPlaceholderName(Object? value) {
    if (isMissingOrBlank(value)) return true;
    final lower = value.toString().trim().toLowerCase();
    return lower == 'user' || lower == 'مستخدم';
  }

  final patch = <String, dynamic>{
    'last_login': timestampValue ?? FieldValue.serverTimestamp(),
  };

  final cleanEmail = authEmail?.trim();
  if (cleanEmail != null &&
      cleanEmail.isNotEmpty &&
      isMissingOrBlank(data['email'])) {
    patch['email'] = cleanEmail;
  }

  final cleanName = authDisplayName?.trim();
  if (!isCustomized &&
      cleanName != null &&
      cleanName.isNotEmpty &&
      !isPlaceholderName(cleanName) &&
      isPlaceholderName(data['name']) &&
      isPlaceholderName(data['display_name']) &&
      isPlaceholderName(data['first_name'])) {
    patch['name'] = cleanName;
  }

  final cleanPhoto = authPhotoUrl?.trim();
  if (!isCustomized &&
      cleanPhoto != null &&
      cleanPhoto.isNotEmpty &&
      isMissingOrBlank(data['avatar_url'])) {
    patch['avatar_url'] = cleanPhoto;
  }

  return patch;
}
