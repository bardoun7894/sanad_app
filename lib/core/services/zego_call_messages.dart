/// User-facing call invitation status/error message keys.
enum ZegoCallMessageKey {
  webUnsupported,
  notReady,
  targetMissing,
  invitationRejected,
  sendFailed,
  calleeNotFound,
  calleeUnreachable,
}

/// Returns a localized user-facing message for [key] in Arabic (`ar`, default),
/// English (`en`), or French (`fr`).
String localizeZegoCallMessage(
  ZegoCallMessageKey key, {
  String locale = 'ar',
}) {
  final lang = locale.toLowerCase().trim();
  if (lang.startsWith('en')) {
    return switch (key) {
      ZegoCallMessageKey.webUnsupported =>
        'Voice calls are only available on the mobile app.',
      ZegoCallMessageKey.notReady =>
        'Call service is not ready right now. Check your connection and try again, or sign out and back in.',
      ZegoCallMessageKey.targetMissing =>
        'Unable to identify the other user for this call.',
      ZegoCallMessageKey.invitationRejected =>
        'Could not deliver the call invitation. The other user may be offline or not reachable yet.',
      ZegoCallMessageKey.sendFailed =>
        'Could not place the call right now. Please try again.',
      ZegoCallMessageKey.calleeNotFound => 'This account no longer exists.',
      ZegoCallMessageKey.calleeUnreachable =>
        'This user may not be signed in, so their phone might not ring. Calling anyway.',
    };
  }
  if (lang.startsWith('fr')) {
    return switch (key) {
      ZegoCallMessageKey.webUnsupported =>
        'Les appels vocaux sont disponibles uniquement sur l\'application mobile.',
      ZegoCallMessageKey.notReady =>
        'Le service d\'appel n\'est pas prêt. Vérifiez votre connexion et réessayez, ou reconnectez-vous.',
      ZegoCallMessageKey.targetMissing =>
        'Impossible d\'identifier le destinataire de l\'appel.',
      ZegoCallMessageKey.invitationRejected =>
        'Impossible de transmettre l\'invitation d\'appel. L\'autre utilisateur est peut-être hors ligne.',
      ZegoCallMessageKey.sendFailed =>
        'Impossible de passer l\'appel pour le moment. Veuillez réessayer.',
      ZegoCallMessageKey.calleeNotFound => 'Ce compte n\'existe plus.',
      ZegoCallMessageKey.calleeUnreachable =>
        'Cet utilisateur n\'est peut-être pas connecté et son téléphone pourrait ne pas sonner. Appel en cours.',
    };
  }
  return switch (key) {
    ZegoCallMessageKey.webUnsupported =>
      'المكالمات الصوتية متاحة عبر تطبيق الجوال فقط.',
    ZegoCallMessageKey.notReady =>
      'خدمة المكالمات غير جاهزة حالياً. يرجى التحقق من الاتصال والمحاولة مجدداً، أو تسجيل الخروج ثم الدخول.',
    ZegoCallMessageKey.targetMissing =>
      'تعذر تحديد حساب الطرف الآخر لإجراء المكالمة.',
    ZegoCallMessageKey.invitationRejected =>
      'تعذر إيصال طلب المكالمة. قد يكون الطرف الآخر غير متصل حالياً أو لم يفعّل الإشعارات بعد.',
    ZegoCallMessageKey.sendFailed =>
      'تعذر إجراء المكالمة حالياً. يرجى المحاولة مرة أخرى.',
    ZegoCallMessageKey.calleeNotFound => 'هذا الحساب غير موجود حالياً.',
    ZegoCallMessageKey.calleeUnreachable =>
      'قد لا يكون الطرف الآخر متصلاً الآن، لذا قد لا يرن هاتفه. جاري الاتصال على أي حال.',
  };
}
