import 'dart:async';

import 'package:get/get.dart';
import 'package:rxdart/rxdart.dart' hide Rx;
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/sarfiyat_app.dart';
import '../../data/app_repository.dart';
import '../finance/shared_fund.dart';
import '../models/domain_models.dart';

class SessionController extends GetxController {
  SessionController(this._preferences);

  final SharedPreferences _preferences;
  final AppRepository repository = Get.find<AppRepository>();
  final profile = Rxn<AppUserProfile>();
  final selectedAccount = Rxn<FinancialAccount>();
  final busy = false.obs;
  StreamSubscription<AppUserProfile?>? _profileSubscription;
  String? _refreshingUserId;

  Stream<SharedFund?>? _fund;
  bool get mobileFund =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
  Stream<SharedFund?> fundFor(FinancialAccount? account) {
    if (!mobileFund) return fund;
    final uid = profile.value?.uid;
    if (account == null || uid == null) return Stream.value(SharedFund([]));
    return watchAccountFund(
        account,
        repository.watchTreasuries(account.id, ownerUid: uid),
        repository.watchTreasuryIncoming);
  }

  // Share one set of incoming listeners across the dashboard, card and report.
  // Drop the replay buffer when the last screen leaves or the user changes.
  Stream<SharedFund?> get fund => _fund ??= profile.stream
      .startWith(profile.value)
      .distinct((a, b) =>
          a?.uid == b?.uid && listEquals(a?.accountIds, b?.accountIds))
      .switchMap<SharedFund?>((user) {
        if (user == null) return Stream.value(null);
        return watchSharedFund(
          repository.watchAccountDirectory(user, completeOnly: true),
          repository.watchTreasuryIncoming,
        ).cast<SharedFund?>().startWith(null);
      })
      .doOnCancel(() => _fund = null)
      .shareReplay(maxSize: 1);

  bool get onboardingDone => _preferences.getBool('onboarding_done') == true;

  String? get activeAccountId =>
      selectedAccount.value?.id ?? expenseSummaryAccountId;

  String? get expenseSummaryAccountId {
    final userId = repository.currentUser?.uid;
    if (userId == null) return null;
    return _preferences.getString('expense_summary_account:$userId');
  }

  Future<void> rememberExpenseSummaryAccount(String accountId) async {
    final userId = repository.currentUser?.uid;
    if (userId == null) return;
    await _preferences.setString('expense_summary_account:$userId', accountId);
  }

  Future<void> completeOnboarding() async {
    await _preferences.setBool('onboarding_done', true);
    Get.offAllNamed(AppRoutes.auth);
  }

  Future<void> bootstrap() async {
    if (!onboardingDone) {
      Get.offAllNamed(AppRoutes.onboarding);
      return;
    }
    if (repository.currentUser == null) {
      Get.offAllNamed(AppRoutes.auth);
      return;
    }
    await openSession();
  }

  Future<void> openSession() async {
    busy.value = true;
    try {
      final user = repository.currentUser;
      if (user == null) {
        Get.offAllNamed(AppRoutes.auth);
        return;
      }

      // Opening the app must not depend on Firestore. A usable profile is
      // available synchronously, while cache hydration and invite repair run
      // after the home screen is visible.
      if (profile.value?.uid != user.uid) {
        profile.value = AppUserProfile(
          uid: user.uid,
          name: user.displayName?.isNotEmpty == true
              ? user.displayName!
              : 'مستخدم صرفياتي',
          email: user.email ?? '',
          role: 'owner',
          accountIds: const [],
          photoUrl: user.photoURL,
        );
      }
      Get.offAllNamed(AppRoutes.home);
      if (_refreshingUserId != user.uid) {
        _refreshingUserId = user.uid;
        unawaited(
          _hydrateAndRefreshProfile(user.uid).whenComplete(() {
            if (_refreshingUserId == user.uid) _refreshingUserId = null;
          }),
        );
      }
    } finally {
      busy.value = false;
    }
  }

  Future<void> _hydrateAndRefreshProfile(String userId) async {
    final cached = await repository.readCachedProfile().timeout(
          const Duration(milliseconds: 800),
          onTimeout: () => null,
        );
    if (repository.currentUser?.uid != userId) return;
    if (cached != null) profile.value = cached;

    await _profileSubscription?.cancel();
    if (repository.currentUser?.uid != userId) return;
    _profileSubscription = repository.profileStream().listen(
      (value) {
        if (value != null && repository.currentUser?.uid == userId) {
          profile.value = value;
        }
      },
      onError: (_) {},
    );

    try {
      final refreshed = await repository.ensureProfile().timeout(
            const Duration(seconds: 15),
          );
      if (repository.currentUser?.uid == userId) profile.value = refreshed;
    } catch (error, stackTrace) {
      if (kDebugMode) {
        debugPrint('[invite-sync] background refresh failed: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
      // تستمر الواجهة بالبيانات المحلية، وتعيد snapshots المزامنة عند عودة الشبكة.
    }
  }

  Future<void> refreshProfile() async {
    final userId = repository.currentUser?.uid;
    if (userId == null || _refreshingUserId == userId) return;
    _refreshingUserId = userId;
    try {
      await _hydrateAndRefreshProfile(userId);
    } finally {
      if (_refreshingUserId == userId) _refreshingUserId = null;
    }
  }

  Future<void> continueFromSplash() async {
    if (!onboardingDone) {
      Get.offAllNamed(AppRoutes.onboarding);
    } else if (repository.currentUser == null) {
      Get.offAllNamed(AppRoutes.auth);
    } else {
      await openSession();
    }
  }

  void chooseAccount(FinancialAccount account) {
    selectedAccount.value = account;
    unawaited(rememberExpenseSummaryAccount(account.id));
  }

  Future<void> logout() async {
    selectedAccount.value = null;
    profile.value = null;
    _refreshingUserId = null;
    await _profileSubscription?.cancel();
    await repository.signOut();
    Get.offAllNamed(AppRoutes.auth);
  }

  @override
  void onClose() {
    _profileSubscription?.cancel();
    super.onClose();
  }
}
