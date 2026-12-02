import '../models/user_model.dart';
import 'api_client.dart';
import 'onboarding_controller.dart';
import 'session_controller.dart';

/// Auth operations via the REST API.
class AuthApiService {
  AuthApiService([AlloApi? api]) : _api = api ?? AlloApi.instance;

  final AlloApi _api;

  Future<UserModel> login(String email, String password) async {
    final user = await _api.login(email, password);
    return UserModel.fromJson(user);
  }

  Future<void> logout() async {
    await _api.logout();
  }

  Future<UserModel> getCurrentUser() async {
    try {
      final data = await _api.get('/auth/me');
      var user = UserModel.fromJson(data);
      user = await _mergeCardAndSession(user);
      await _api.persistUserCard(user);
      return user;
    } on AlloException catch (e) {
      if (e.isUnauthorized) rethrow;
      // /auth/me may fail on payout enrichment; the user card still works.
      final recovered = await _recoverWithoutMe();
      if (recovered != null) return recovered;
      rethrow;
    }
  }

  Future<UserModel> _mergeCardAndSession(UserModel user) async {
    var next = user;
    final storedId = next.id.isNotEmpty ? next.id : await _api.getStoredUserId();
    if (storedId != null && storedId.isNotEmpty) {
      try {
        final card = UserModel.fromJson(await _api.get('/users/$storedId'));
        next = next.mergedWith(card);
      } catch (_) {}
    }
    next = await OnboardingController.instance.overlay(next);
    final session = SessionController.instance.user;
    if (session != null) next = next.mergedWith(session);
    return next;
  }

  Future<UserModel?> _recoverWithoutMe() async {
    final storedId = await _api.getStoredUserId() ??
        SessionController.instance.user?.id;
    if (storedId != null && storedId.isNotEmpty) {
      try {
        var user = UserModel.fromJson(await _api.get('/users/$storedId', null, true));
        user = await _mergeCardAndSession(user);
        await _api.persistUserCard(user);
        return user;
      } catch (_) {}
    }

    final cached = await _api.getStoredUserCard();
    if (cached != null && _hasDisplayableProfile(cached)) {
      return _mergeCardAndSession(cached);
    }

    final session = SessionController.instance.user;
    if (session != null &&
        session.id.isNotEmpty &&
        _hasDisplayableProfile(session)) {
      return OnboardingController.instance.overlay(session);
    }
    return null;
  }

  static bool _hasDisplayableProfile(UserModel user) {
    return user.name.trim().isNotEmpty ||
        user.email.trim().isNotEmpty ||
        (user.phone?.trim().isNotEmpty ?? false);
  }

  /// Live API accepts POST /auth/password (PATCH returns 405).
  /// Sends camelCase and snake_case so both server variants accept it.
  /// Returns true when the access token still carries must_change_password.
  Future<bool> changePassword(String currentPassword, String newPassword) async {
    final data = await _api.post('/auth/password', {
      'currentPassword': currentPassword,
      'newPassword': newPassword,
      'current_password': currentPassword,
      'new_password': newPassword,
    });
    return data['signInAgain'] == true;
  }

  /// Saves the signed-in user's own phone and email. A blank field is left as-is.
  Future<void> updateContact({String? phone, String? email}) async {
    await _api.post('/auth/contact', {
      'phone': phone?.trim() ?? '',
      'email': email?.trim() ?? '',
    });
  }
}
