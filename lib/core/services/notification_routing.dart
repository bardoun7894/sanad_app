import '../../routes/app_routes.dart';

/// Normalizes an incoming notification `action_route` so legacy aliases and
/// minor formatting differences never hit GoRouter's unknown-route error page.
String? normalizeNotificationRoute(String? raw) {
  if (raw == null) return null;
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  final withSlash = trimmed.startsWith('/') ? trimmed : '/$trimmed';
  switch (withSlash) {
    case '/home':
      return AppRoutes.home;
    case '/support-chat':
      return AppRoutes.userSupportChat;
    default:
      return withSlash;
  }
}

/// Booking notification types sent to a therapist (recipientRole == 'therapist').
const _therapistBookingTypes = {
  'new_booking',
  'booking_confirmed',
  'booking_cancelled',
  'booking_reminder',
};

/// Route for a therapist-targeted booking notification that opens the booking detail,
/// or falls back to AppRoutes.therapistBookings if no bookingId is present.
/// Never routes to chat. Returns null for non-therapist role or non-booking notifications.
String? therapistNotificationRoute(Map<String, dynamic> data) {
  final role = data['recipientRole'] ?? data['recipient_role'];
  if (role != 'therapist') return null;
  if (!_therapistBookingTypes.contains(data['type'])) return null;
  final bookingId = (data['bookingId'] ?? data['booking_id']) as String?;
  if (bookingId != null && bookingId.isNotEmpty) {
    return '${AppRoutes.therapistBookingDetail}/$bookingId';
  }
  return AppRoutes.therapistBookings;
}

const _communityNotificationTypes = {
  'community_comment',
  'community_official_reply',
  'community_reaction',
  'community_official_post',
  'community_new_post',
  'official_sanad_post',
  'community',
};

/// Route for community notifications (comment, reaction, official post).
String? communityNotificationRoute(Map<String, dynamic> data) {
  final type = data['type']?.toString();
  if (type == null || !_communityNotificationTypes.contains(type)) return null;
  final actionRoute =
      (data['action_route'] ?? data['actionRoute'] ?? data['route'])
          ?.toString();
  if (actionRoute != null && actionRoute.startsWith(AppRoutes.community)) {
    return actionRoute;
  }
  final postId = (data['postId'] ?? data['post_id'])?.toString();
  final isOfficial =
      type == 'official_sanad_post' || type == 'community_official_post';
  if (postId != null && postId.isNotEmpty) {
    final tabQuery = isOfficial ? '&tab=official' : '';
    return '${AppRoutes.community}?postId=$postId$tabQuery';
  }
  return isOfficial ? '${AppRoutes.community}?tab=official' : AppRoutes.community;
}

/// Route for monthly gamification notifications (Spec 008 — badges, 10h timer, wallet).
String? gamificationNotificationRoute(Map<String, dynamic> data) {
  final type = data['type']?.toString();
  switch (type) {
    case 'monthly_badge':
      return AppRoutes.badges;
    case 'challenge_ready':
      final actionRoute =
          (data['action_route'] ?? data['actionRoute'] ?? data['route'])
              ?.toString();
      if (actionRoute != null && actionRoute.isNotEmpty) return actionRoute;
      return AppRoutes.home;
    case 'challenge_reward':
    case 'wallet_reward':
      return AppRoutes.wallet;
    default:
      return null;
  }
}

/// Route for post-session rating nudges (Spec 014: `type == 'rate_session'`).
String? reviewNotificationRoute(Map<String, dynamic> data) {
  final type = data['type']?.toString();
  if (type != 'rate_session') return null;
  final bookingId = (data['bookingId'] ?? data['booking_id'])?.toString();
  if (bookingId != null && bookingId.isNotEmpty) {
    return '${AppRoutes.leaveReview}?bookingId=$bookingId';
  }
  return AppRoutes.bookings;
}

