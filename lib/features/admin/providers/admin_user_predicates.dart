/// Canonical user classification predicates shared across Dashboard, Users List,
/// Reports, Data Management, Signup Health, and Patient Profile screens so
/// every screen computes identical user, premium, and incomplete-profile counts.

/// Demo / store-reviewer accounts excluded from all canonical metrics.
bool isDemoUser(Map<String, dynamic> data) => data['is_demo'] == true;

/// Soft-deleted accounts excluded from all canonical dashboard metrics.
bool isDeletedUserData(Map<String, dynamic> data) =>
    data['is_deleted'] == true || data['account_deleted'] == true;

/// Canonical premium subscriber predicate shared across Dashboard, Users list,
/// Notifications Studio, Reports, Patient Profile, and User Journey insights.
bool isPremiumUserData(Map<String, dynamic> data) {
  if (data['is_premium'] == true) return true;
  final status = (data['subscription_status'] as String? ?? '').toLowerCase();
  return status == 'active' || status == 'premium' || status == 'trialing';
}

/// Anonymous / guest accounts (matching [isGuestUser] in AdminUsersProvider)
/// must not inflate Dashboard user totals or diverge from Users / User Journey.
bool isGuestUserData(Map<String, dynamic> data) {
  final provider = (data['auth_provider'] as String?)?.trim().toLowerCase();
  if (provider == 'anonymous') return true;
  final email = (data['email'] as String? ?? '').trim();
  final phone = ((data['phone_number'] ?? data['phone'] ?? data['whatsapp_number'])
              as String? ??
          '')
      .trim();
  final noEmail = email.isEmpty || email == 'No Email';
  final noPhone = phone.isEmpty;
  final unknownProvider =
      provider == null || provider.isEmpty || provider == 'unknown';
  return unknownProvider && noEmail && noPhone;
}
