import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:zego_uikit_prebuilt_call/zego_uikit_prebuilt_call.dart';
import 'package:zego_uikit_signaling_plugin/zego_uikit_signaling_plugin.dart';
import 'app_config.dart';
import 'zego_call_diagnostics.dart';
import 'zego_call_history_store.dart';
import 'zego_call_messages.dart';

export 'zego_call_messages.dart';

/// Centralized service for Zego Call Invitation system.
///
/// Handles:
/// - Initialization on login / uninit on logout
/// - Automatic re-initialization on mobile before sending when not registered
/// - One-shot stale-session recovery (`force` reinit + retry) on send failure
/// - Programmatic call sending with localized Arabic/English/French errors
/// - Event callbacks that write to Firestore `call_invites` for history tracking
class ZegoCallService {
  ZegoCallService._({
    FirebaseFirestore? firestore,
    bool? isWebOverride,
    bool Function()? sdkIsInit,
    Future<void> Function(
      int appId,
      String appSign,
      String userId,
      String userName,
    )?
    sdkInit,
    Future<bool> Function({
      required String targetUserId,
      required String targetUserName,
      required bool isVideoCall,
      required int timeoutSeconds,
      required String callID,
    })?
    sdkSend,
    Future<void> Function()? sdkUninit,
    int Function()? appIdProvider,
    String Function()? appSignProvider,
    Future<void> Function()? loadConfigProvider,
    Duration? retryBaseDelay,
  }) : _store = ZegoCallHistoryStore(firestore: firestore),
       _isWebOverride = isWebOverride,
       _sdkIsInitOverride = sdkIsInit,
       _sdkInitOverride = sdkInit,
       _sdkSendOverride = sdkSend,
       _sdkUninitOverride = sdkUninit,
       _appIdProvider = appIdProvider,
       _appSignProvider = appSignProvider,
       _loadConfigProvider = loadConfigProvider,
       _retryBaseDelay = retryBaseDelay ?? const Duration(seconds: 2);

  static final ZegoCallService instance = ZegoCallService._();

  @visibleForTesting
  factory ZegoCallService.forTest({
    FirebaseFirestore? firestore,
    bool isWeb = false,
    required bool Function() sdkIsInit,
    required Future<void> Function(
      int appId,
      String appSign,
      String userId,
      String userName,
    )
    sdkInit,
    required Future<bool> Function({
      required String targetUserId,
      required String targetUserName,
      required bool isVideoCall,
      required int timeoutSeconds,
      required String callID,
    })
    sdkSend,
    Future<void> Function()? sdkUninit,
    int Function()? appIdProvider,
    String Function()? appSignProvider,
    Future<void> Function()? loadConfigProvider,
    Duration retryBaseDelay = Duration.zero,
  }) {
    return ZegoCallService._(
      firestore: firestore,
      isWebOverride: isWeb,
      sdkIsInit: sdkIsInit,
      sdkInit: sdkInit,
      sdkSend: sdkSend,
      sdkUninit: sdkUninit,
      appIdProvider: appIdProvider ?? () => 123456,
      appSignProvider: appSignProvider ?? () => 'test-app-sign',
      loadConfigProvider: loadConfigProvider ?? () async {},
      retryBaseDelay: retryBaseDelay,
    );
  }

  final ZegoCallHistoryStore _store;
  final bool? _isWebOverride;
  final bool Function()? _sdkIsInitOverride;
  final Future<void> Function(
    int appId,
    String appSign,
    String userId,
    String userName,
  )?
  _sdkInitOverride;
  final Future<bool> Function({
    required String targetUserId,
    required String targetUserName,
    required bool isVideoCall,
    required int timeoutSeconds,
    required String callID,
  })?
  _sdkSendOverride;
  final Future<void> Function()? _sdkUninitOverride;
  final int Function()? _appIdProvider;
  final String Function()? _appSignProvider;
  final Future<void> Function()? _loadConfigProvider;
  final Duration _retryBaseDelay;

  bool get _isWeb => _isWebOverride ?? kIsWeb;
  bool get _sdkIsInit =>
      _sdkIsInitOverride?.call() ??
      ZegoUIKitPrebuiltCallInvitationService().isInit;

  /// Notification channel identity matching the ZEGOCLOUD console exactly.
  static const String _channelId = 'ZegoUIKit';
  static const String _channelName = 'Call Notifications';
  static const String _channelSound = 'call';

  bool _initialized = false;
  bool _inActiveCall = false;
  String? _currentUserId;
  String? _lastUserId;
  String? _lastUserName;
  Future<bool>? _initInFlight;
  String? _initInFlightUserId;
  void Function(String callID)? _onCallCompleted;

  /// Reason for the most recent SDK error, reset before each login and send.
  String? _lastErrorReason;

  /// Keep the last SDK error so failures can be diagnosed from Firestore.
  @visibleForTesting
  void recordSdkError({required int code, required String message}) {
    _lastErrorReason = zegoErrorReason(code: code, message: message);
    debugPrint('ZegoCallService: SDK error: $_lastErrorReason');
  }

  bool get isInCall => _inActiveCall;
  bool get isRegistered => _initialized && _sdkIsInit;

  /// Initialize Zego call invitation service for the current user.
  /// When [force] is true, tears down any existing session before re-init.
  Future<bool> init({
    required String userId,
    required String userName,
    void Function(String callID)? onCallCompleted,
    bool force = false,
  }) async {
    final effectiveUserId = userId.trim();
    if (effectiveUserId.isEmpty) {
      debugPrint('ZegoCallService: skipped init — empty userId');
      return false;
    }
    final effectiveUserName = normalizeZegoUserName(userName, effectiveUserId);

    if (onCallCompleted != null) {
      _onCallCompleted = onCallCompleted;
    }
    _lastUserId = effectiveUserId;
    _lastUserName = effectiveUserName;

    if (_isWeb) {
      debugPrint('ZegoCallService: skipped on web (calls are mobile-only)');
      return false;
    }

    if (!force &&
        _initInFlight != null &&
        _initInFlightUserId == effectiveUserId) {
      return _initInFlight!;
    }

    final previousInit = _initInFlight;
    final future = () async {
      if (previousInit != null) {
        try {
          await previousInit;
        } catch (_) {}
      }
      return _runInit(
        userId: effectiveUserId,
        userName: effectiveUserName,
        force: force,
      );
    }();
    _initInFlight = future;
    _initInFlightUserId = effectiveUserId;
    try {
      return await future;
    } finally {
      if (identical(_initInFlight, future)) {
        _initInFlight = null;
        _initInFlightUserId = null;
      }
    }
  }

  Future<bool> _runInit({
    required String userId,
    required String userName,
    bool force = false,
  }) async {
    if (!force && _initialized && _currentUserId == userId && isRegistered) {
      debugPrint('ZegoCallService: Already registered for $userId, keeping it');
      return true;
    }
    if (_initialized || (force && _sdkIsInit)) {
      await uninit(recordSignOut: false);
    }

    if (const bool.fromEnvironment('STORE_SCREENSHOTS')) return false;

    var appId = _appIdProvider?.call() ?? AppConfig.zegoAppId;
    var appSign = _appSignProvider?.call() ?? AppConfig.zegoAppSign;

    if (appId == 0 || appSign.isEmpty) {
      try {
        await (_loadConfigProvider?.call() ?? AppConfig.loadFromFirestore());
      } catch (e) {
        debugPrint('ZegoCallService: Config reload failed: $e');
      }
      appId = _appIdProvider?.call() ?? AppConfig.zegoAppId;
      appSign = _appSignProvider?.call() ?? AppConfig.zegoAppSign;
    }

    if (appId == 0 || appSign.isEmpty) {
      debugPrint(
        'ZegoCallService: MISCONFIGURED — appId=$appId '
        'appSign=${appSign.isEmpty ? "empty" : "set"}.',
      );
      await _store.recordRegistration(userId, false, reason: 'not_configured');
      return false;
    }

    const maxAttempts = 3;
    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      _lastErrorReason = null;
      try {
        if (_sdkInitOverride != null) {
          await _sdkInitOverride(appId, appSign, userId, userName);
        } else {
          await _initSdk(
            appId: appId,
            appSign: appSign,
            userId: userId,
            userName: userName,
          );
        }

        if (_sdkIsInit) {
          _initialized = true;
          _currentUserId = userId;
          debugPrint('ZegoCallService: Registered $userId (attempt $attempt)');
          // isInit is true even when the ZIM login failed, so keep the error
          // next to the flag instead of reporting a clean registration.
          await _store.recordRegistration(
            userId,
            true,
            reason: _lastErrorReason,
          );
          return true;
        }

        debugPrint(
          'ZegoCallService: init() returned but SDK reports not initialized '
          '(attempt $attempt/$maxAttempts)',
        );
      } catch (e, st) {
        debugPrint('ZegoCallService: Init attempt $attempt failed: $e');
        debugPrintStack(stackTrace: st);
      }

      if (attempt < maxAttempts && _retryBaseDelay > Duration.zero) {
        await Future.delayed(_retryBaseDelay * attempt);
      }
    }

    debugPrint(
      'ZegoCallService: FAILED to register $userId after $maxAttempts attempts.',
    );
    await _store.recordRegistration(
      userId,
      false,
      reason: _lastErrorReason ?? 'init_failed',
    );
    return false;
  }

  Future<void> _initSdk({
    required int appId,
    required String appSign,
    required String userId,
    required String userName,
  }) {
    return ZegoUIKitPrebuiltCallInvitationService().init(
      appID: appId,
      appSign: appSign,
      userID: userId,
      userName: userName,
      plugins: [ZegoUIKitSignalingPlugin()],
      config: ZegoCallInvitationConfig(
        missedCall: ZegoCallInvitationMissedCallConfig(
          enabled: true,
          enableDialBack: true,
        ),
      ),
      notificationConfig: ZegoCallInvitationNotificationConfig(
        androidNotificationConfig: ZegoCallAndroidNotificationConfig(
          showOnLockedScreen: true,
          showOnFullScreen: true,
          callChannel: ZegoCallAndroidNotificationChannelConfig(
            channelID: _channelId,
            channelName: _channelName,
            sound: _channelSound,
            icon: 'notification_icon',
          ),
          missedCallChannel: ZegoCallAndroidNotificationChannelConfig(
            channelID: '${_channelId}_missed',
            channelName: 'Missed Calls',
            icon: 'notification_icon',
          ),
        ),
        iOSNotificationConfig: ZegoCallIOSNotificationConfig(
          isSandboxEnvironment: kDebugMode,
          systemCallingIconName: 'AppIcon',
        ),
      ),
      requireConfig: (ZegoCallInvitationData data) {
        _inActiveCall = true;
        final config = ZegoCallInvitationType.videoCall == data.type
            ? ZegoUIKitPrebuiltCallConfig.oneOnOneVideoCall()
            : ZegoUIKitPrebuiltCallConfig.oneOnOneVoiceCall();
        config.duration.isVisible = true;
        return config;
      },
      events: ZegoUIKitPrebuiltCallEvents(onCallEnd: _onCallEnd),
      invitationEvents: ZegoUIKitPrebuiltCallInvitationEvents(
        onError: (error) =>
            recordSdkError(code: error.code, message: error.message),
        onOutgoingCallSent: _onOutgoingCallSent,
        onOutgoingCallAccepted: _onOutgoingCallAccepted,
        onOutgoingCallDeclined: _onOutgoingCallDeclined,
        onOutgoingCallRejectedCauseBusy: _onOutgoingCallRejectedCauseBusy,
        onOutgoingCallTimeout: _onOutgoingCallTimeout,
        onOutgoingCallCancelButtonPressed: _onOutgoingCallCancelled,
        onIncomingCallReceived: _onIncomingCallReceived,
        onIncomingCallTimeout: _onIncomingCallTimeout,
      ),
    );
  }

  /// Uninitialize Zego call invitation service (call on logout).
  /// Pass [recordSignOut] = false during internal re-initialization so
  /// Firestore does not record a transient `signed_out` error state.
  Future<void> uninit({bool recordSignOut = true}) async {
    if (!_initialized && !_sdkIsInit) return;

    final userId = _currentUserId;
    try {
      if (_sdkUninitOverride != null) {
        await _sdkUninitOverride();
      } else {
        await ZegoUIKitPrebuiltCallInvitationService().uninit();
      }
      debugPrint('ZegoCallService: Uninitialized');
    } catch (e, st) {
      debugPrint('ZegoCallService: Uninit failed: $e');
      debugPrintStack(stackTrace: st);
    } finally {
      _initialized = false;
      _inActiveCall = false;
      _currentUserId = null;
      if (recordSignOut) {
        _lastUserId = null;
        _lastUserName = null;
      }
    }
    if (recordSignOut && userId != null) {
      await _store.recordRegistration(userId, false, reason: 'signed_out');
    }
  }

  static ({bool ok, String? error, String? warning}) _failure(
    ZegoCallMessageKey key,
    String locale, {
    String? warning,
  }) => (
    ok: false,
    error: localizeZegoCallMessage(key, locale: locale),
    warning: warning,
  );

  /// Send a call invitation to a target user with mobile auto-reinit and
  /// one-shot stale-session recovery.
  Future<({bool ok, String? error, String? warning})> sendCallInvitation({
    required String targetUserId,
    required String targetUserName,
    bool isVideoCall = false,
    String? callID,
    int timeoutSeconds = 60,
    String? callerUserId,
    String? callerName,
    String? chatId,
    String locale = 'ar',
  }) async {
    if (_isWeb) {
      return _failure(ZegoCallMessageKey.webUnsupported, locale);
    }

    final effectiveTargetUserId = targetUserId.trim();
    if (effectiveTargetUserId.isEmpty) {
      return _failure(ZegoCallMessageKey.targetMissing, locale);
    }
    final effectiveTargetUserName = normalizeZegoUserName(
      targetUserName,
      effectiveTargetUserId,
    );

    final trimmedCallerUserId = callerUserId?.trim();
    final retryUserId =
        (trimmedCallerUserId != null && trimmedCallerUserId.isNotEmpty)
        ? trimmedCallerUserId
        : (_currentUserId ?? _lastUserId)?.trim();
    final trimmedCallerName = callerName?.trim();
    final matchingLastName = (_lastUserId == retryUserId)
        ? _lastUserName?.trim()
        : null;
    final retryUserName = normalizeZegoUserName(
      (trimmedCallerName != null && trimmedCallerName.isNotEmpty)
          ? trimmedCallerName
          : matchingLastName,
      retryUserId ?? '',
    );
    var reinitializedBeforeSend = false;

    if (!isRegistered && retryUserId != null && retryUserId.isNotEmpty) {
      debugPrint(
        'ZegoCallService: Not registered before send — auto-reinit for $retryUserId',
      );
      reinitializedBeforeSend = true;
      await init(
        userId: retryUserId,
        userName: retryUserName,
        onCallCompleted: _onCallCompleted,
      );
    }

    if (!isRegistered) {
      return _failure(ZegoCallMessageKey.notReady, locale);
    }

    final warning = await _store.calleeReachabilityWarning(
      effectiveTargetUserId,
      locale: locale,
    );
    if (warning != null) {
      debugPrint(
        'ZegoCallService: $effectiveTargetUserId may be unreachable — $warning',
      );
    }

    final effectiveCallId =
        callID ?? generateZegoCallId(trimmedCallerUserId ?? '', effectiveTargetUserId);
    final shouldRecordInvite =
        trimmedCallerUserId != null &&
        trimmedCallerUserId.isNotEmpty &&
        callerName != null;

    Future<void> markInviteFailed(String fallbackReason) async {
      if (!shouldRecordInvite) return;
      await _store.updateCallStatus(
        effectiveCallId,
        'failed',
        failureReason: _lastErrorReason ?? fallbackReason,
      );
    }

    try {
      if (shouldRecordInvite) {
        await _store.writeCallInvite(
          callId: effectiveCallId,
          callerId: trimmedCallerUserId,
          callerName: normalizeZegoUserName(callerName, trimmedCallerUserId),
          calleeId: effectiveTargetUserId,
          calleeName: effectiveTargetUserName,
          chatId: chatId ?? '',
        );
      }

      Future<bool> invokeSend() => _sdkSendOverride != null
          ? _sdkSendOverride(
              targetUserId: effectiveTargetUserId,
              targetUserName: effectiveTargetUserName,
              isVideoCall: isVideoCall,
              timeoutSeconds: timeoutSeconds,
              callID: effectiveCallId,
            )
          : ZegoUIKitPrebuiltCallInvitationService().send(
              invitees: [
                ZegoCallUser(effectiveTargetUserId, effectiveTargetUserName),
              ],
              isVideoCall: isVideoCall,
              resourceID: 'zegouikit_call',
              timeoutSeconds: timeoutSeconds,
              callID: effectiveCallId,
            );

      _lastErrorReason = null;
      var result = await invokeSend();
      debugPrint('ZegoCallService: Send result: $result');

      // One-shot stale-session recovery when ZIM session died silently.
      if (!result &&
          !reinitializedBeforeSend &&
          retryUserId != null &&
          retryUserId.isNotEmpty) {
        debugPrint(
          'ZegoCallService: send() returned false on active session — '
          'forcing one-shot reinit for $retryUserId and retrying',
        );
        final recovered = await init(
          userId: retryUserId,
          userName: retryUserName,
          onCallCompleted: _onCallCompleted,
          force: true,
        );
        if (recovered && isRegistered) {
          result = await invokeSend();
          debugPrint('ZegoCallService: Retry send result: $result');
        }
      }

      if (result == true) return (ok: true, error: null, warning: warning);
      await markInviteFailed('send_returned_false');
      return _failure(ZegoCallMessageKey.invitationRejected, locale, warning: warning);
    } catch (e, st) {
      debugPrint('ZegoCallService: Send failed: $e');
      debugPrintStack(stackTrace: st);
      await markInviteFailed('send_exception');
      return _failure(ZegoCallMessageKey.sendFailed, locale);
    }
  }

  void _onCallEnd(ZegoCallEndEvent event, VoidCallback defaultAction) {
    _inActiveCall = false;
    debugPrint('ZegoCallService: Call ended, reason: ${event.reason}');
    defaultAction();

    if (event.reason == ZegoCallEndReason.remoteHangUp ||
        event.reason == ZegoCallEndReason.localHangUp) {
      _store.autoCompleteBooking(event.callID);
      _onCallCompleted?.call(event.callID);
    }
  }

  void _onOutgoingCallSent(
    String callID,
    ZegoCallUser caller,
    ZegoCallInvitationType callType,
    List<ZegoCallUser> callees,
    String customData,
  ) {
    _store.updateCallStatus(callID, 'ringing');
  }

  void _onIncomingCallReceived(
    String callID,
    ZegoCallUser caller,
    ZegoCallInvitationType callType,
    List<ZegoCallUser> callees,
    String customData,
  ) {
    _store.updateCallStatus(callID, 'delivered');
  }

  void _onOutgoingCallCancelled() {
    debugPrint('ZegoCallService: Caller cancelled the outgoing call');
  }

  void _onOutgoingCallRejectedCauseBusy(
    String callID,
    ZegoCallUser callee,
    String customData,
  ) {
    _store.updateCallStatus(callID, 'busy');
  }

  void _onOutgoingCallAccepted(String callID, ZegoCallUser callee) {
    _store.updateCallStatus(callID, 'accepted');
  }

  void _onOutgoingCallDeclined(
    String callID,
    ZegoCallUser callee,
    String customData,
  ) {
    _store.updateCallStatus(callID, 'declined');
  }

  void _onOutgoingCallTimeout(
    String callID,
    List<ZegoCallUser> callees,
    bool isVideoCall,
  ) {
    _store.updateCallStatus(callID, 'missed');
  }

  void _onIncomingCallTimeout(String callID, ZegoCallUser caller) {
    _store.updateCallStatus(callID, 'missed');
  }
}
