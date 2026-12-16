import 'dart:async';

import 'package:flutter/material.dart';

import '../../domain/expediteur_identity.dart';
import '../../l10n/l10n.dart';
import '../../models/user_model.dart';
import '../../services/auth_api_service.dart';
import '../../services/auth_service.dart';
import '../../services/onboarding_controller.dart';
import '../../services/places_api_service.dart';
import '../../services/session_controller.dart';
import '../../services/api_client.dart';
import '../../theme/app_theme.dart';
import '../../widgets/password_update_fields.dart';
import '../../widgets/ville_picker.dart';

class CompleteProfileScreen extends StatefulWidget {
  const CompleteProfileScreen({super.key});

  @override
  State<CompleteProfileScreen> createState() => _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends State<CompleteProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _company = TextEditingController();
  final _cin = TextEditingController();
  final _currentPassword = TextEditingController();
  final _newPassword = TextEditingController();
  final _confirmPassword = TextEditingController();

  UserModel? _user;
  PickedVille? _pickedPlace;
  IdentityKind? _identityKind;
  bool _loading = true;
  bool _saving = false;
  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _phone.dispose();
    _address.dispose();
    _company.dispose();
    _cin.dispose();
    _currentPassword.dispose();
    _newPassword.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  void _applyUser(UserModel user) {
    if (!mounted) return;
    _phone.text = user.phone ?? '';
    _address.text = user.address ?? '';
    _company.text = user.company ?? '';
    _cin.text = user.identityValue ?? user.cin ?? '';
    setState(() {
      _user = user;
      _identityKind = user.identityKind;
      _loading = false;
      _error = null;
    });
    unawaited(_resolvePlace(user.gouvernorat, user.city));
  }

  Future<void> _resolvePlace(String? gouvernorat, String? city) async {
    final gov = gouvernorat?.trim() ?? '';
    final ville = city?.trim() ?? '';
    if (gov.isEmpty && ville.isEmpty) return;
    if (_pickedPlace != null &&
        _pickedPlace!.gouvernorat.trim().toLowerCase() == gov.toLowerCase() &&
        (ville.isEmpty ||
            _pickedPlace!.ville.trim().toLowerCase() == ville.toLowerCase())) {
      return;
    }
    try {
      final api = PlacesApiService();
      final all = await api.listGouvernorats();
      final active = all.where((g) => g.active).toList();
      GouvernoratPlace? cat;
      if (gov.isNotEmpty) {
        final needle = gov.toLowerCase();
        cat = active.where((g) => g.label.trim().toLowerCase() == needle).firstOrNull ??
            active
                .where((g) {
                  final label = g.label.trim().toLowerCase();
                  return label.contains(needle) || needle.contains(label);
                })
                .firstOrNull;
      }
      if (cat == null) return;

      VillePlace? match;
      if (ville.isNotEmpty) {
        final page = await api.listVilles(
          categoryId: cat.id,
          search: ville,
          pageSize: 50,
        );
        final needle = ville.toLowerCase();
        match = page.rows
                .where((v) => v.name.trim().toLowerCase() == needle)
                .firstOrNull ??
            page.rows
                .where((v) => v.name.trim().toLowerCase().contains(needle))
                .firstOrNull;
      }
      if (!mounted) return;
      setState(() {
        _pickedPlace = PickedVille(
          categoryId: cat!.id,
          villeId: match?.id ?? '',
          gouvernorat: cat.label,
          ville: match?.name ?? ville,
          tarif: cat.tarif,
          weekdays: List<int>.from(cat.weekdays),
        );
      });
    } catch (_) {}
  }

  Future<void> _load() async {
    final cached = SessionController.instance.user;
    if (cached != null && cached.id.isNotEmpty) {
      try {
        _applyUser(await OnboardingController.instance.overlay(cached));
      } catch (_) {}
    }
    try {
      final user = await OnboardingController.instance.overlay(
        await AuthApiService().getCurrentUser(),
      );
      if (!mounted) return;
      _applyUser(user);
    } catch (e) {
      if (!mounted) return;
      if (e is AlloException && e.isUnauthorized) {
        await SessionController.instance.signedOut();
        return;
      }
      if (_user != null) return;
      setState(() {
        _loading = false;
        _error = e is AlloException ? e.message : context.s.cannotLoadProfile;
      });
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _user == null) return;
    final place = _pickedPlace;
    if (place == null || place.villeId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.s.villeRequired)),
      );
      return;
    }
    final phoneBody = UserModel(
      id: _user!.id,
      email: _user!.email,
      name: _user!.name,
      role: _user!.role,
      phone: _phone.text.trim(),
    ).toProfileBody();
    if (!phoneBody.containsKey('phone')) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.s.phoneInvalid)),
      );
      return;
    }
    final identityParsed = parseExpediteurIdentity(
      kind: _identityKind?.apiValue,
      value: _identityKind == null ? '' : _cin.text,
    );
    if (!identityParsed.ok) {
      final issue = identityParsed.issues.first;
      final message = switch (issue.message) {
        'Choisissez CIN ou matricule fiscal' => context.s.identityChooseKind,
        'CIN invalide (8 chiffres)' => context.s.identityCinInvalid,
        'Matricule fiscal invalide' => context.s.identityMatriculeInvalid,
        'Le numéro est obligatoire' => context.s.identityValueRequired,
        _ => issue.message,
      };
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      return;
    }
    setState(() => _saving = true);
    final identity = identityParsed.identity;
    final filled = identity == null
        ? _user!.copyWith(
            phone: phoneBody['phone'] as String,
            address: _address.text.trim(),
            city: place.ville,
            gouvernorat: place.gouvernorat,
            company: _company.text.trim(),
            clearIdentity: true,
            cin: '',
          )
        : _user!.copyWith(
            phone: phoneBody['phone'] as String,
            address: _address.text.trim(),
            city: place.ville,
            gouvernorat: place.gouvernorat,
            company: _company.text.trim(),
            identityKind: identity.kind,
            identityValue: identity.value,
            cin: identity.value,
          );
    try {
      await OnboardingController.instance.saveOverlay(filled);
      SessionController.instance.rememberProfile(filled);
      try {
        final saved = await UserApiService().updateProfile(filled);
        SessionController.instance.rememberProfile(saved);
      } on AlloException catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
        return;
      } catch (_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.s.profileSavedLocally)),
        );
        return;
      }
      final current = _currentPassword.text.trim();
      final next = _newPassword.text.trim();
      if (current.isNotEmpty || next.isNotEmpty) {
        try {
          final signInAgain = await AuthApiService().changePassword(current, next);
          if (signInAgain) {
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(context.s.signInAgain)),
            );
            await SessionController.instance.signedOut();
            return;
          }
          await SessionController.instance.clearMustChangePassword();
        } on AlloException catch (e) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.message)),
          );
          return;
        } catch (_) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.s.passwordUpdateFailed)),
          );
          return;
        }
      }
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      final canPop = Navigator.of(context).canPop();
      messenger.showSnackBar(
        SnackBar(content: Text(context.s.profileSaved)),
      );
      await SessionController.instance.markProfileComplete();
      if (canPop && context.mounted) {
        Navigator.of(context).pop();
      }
    } catch (_) {
      if (!mounted) return;
      SessionController.instance.rememberProfile(filled);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.s.profileSavedLocally)),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      appBar: AppBar(title: Text(s.completeProfileTitle)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: () {
                            setState(() {
                              _loading = true;
                              _error = null;
                            });
                            _load();
                          },
                          child: Text(s.retry),
                        ),
                      ],
                    ),
                  ),
                )
              : Form(
                  key: _formKey,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                    children: [
                      Text(
                        s.completeProfileSubtitle,
                        style: const TextStyle(color: AppColors.textMedium),
                      ),
                      if (_user != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          _user!.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 18,
                          ),
                        ),
                        if (_user!.email.trim().isNotEmpty)
                          Text(
                            _user!.email,
                            style: const TextStyle(color: AppColors.textMedium),
                          ),
                      ],
                      const SizedBox(height: 12),
                      _sectionCard(
                        title: s.personalInfo,
                        child: Column(
                          children: [
                            _field(
                              _phone,
                              s.phone,
                              Icons.phone_outlined,
                              requiredField: true,
                              phone: true,
                            ),
                            _field(
                              _address,
                              s.address,
                              Icons.home_outlined,
                              requiredField: true,
                            ),
                            VillePicker(
                              value: _pickedPlace,
                              onChanged: (place) =>
                                  setState(() => _pickedPlace = place),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      _sectionCard(
                        title: s.company,
                        child: Column(
                          children: [
                            _field(
                              _company,
                              s.company,
                              Icons.storefront_outlined,
                            ),
                            DropdownButtonFormField<IdentityKind?>(
                              // ignore: deprecated_member_use
                              value: _identityKind,
                              decoration: InputDecoration(
                                labelText: s.identityKind,
                                prefixIcon: const Icon(Icons.badge_outlined),
                              ),
                              items: [
                                DropdownMenuItem(
                                  value: null,
                                  child: Text(s.identityNone),
                                ),
                                DropdownMenuItem(
                                  value: IdentityKind.cin,
                                  child: Text(s.identityCin),
                                ),
                                DropdownMenuItem(
                                  value: IdentityKind.matriculeFiscal,
                                  child: Text(s.identityMatricule),
                                ),
                              ],
                              onChanged: (value) => setState(() {
                                _identityKind = value;
                                if (value == null) _cin.clear();
                              }),
                            ),
                            if (_identityKind != null) ...[
                              const SizedBox(height: 12),
                              _field(
                                _cin,
                                s.identityValue,
                                Icons.numbers_outlined,
                                requiredField: true,
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      _sectionCard(
                        title: s.changePassword,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.changePasswordHint,
                              style: const TextStyle(color: AppColors.textMedium),
                            ),
                            const SizedBox(height: 12),
                            PasswordUpdateFields(
                              currentController: _currentPassword,
                              newController: _newPassword,
                              confirmController: _confirmPassword,
                              obscureCurrent: _obscureCurrent,
                              obscureNew: _obscureNew,
                              obscureConfirm: _obscureConfirm,
                              onToggleCurrent: () => setState(
                                () => _obscureCurrent = !_obscureCurrent,
                              ),
                              onToggleNew: () =>
                                  setState(() => _obscureNew = !_obscureNew),
                              onToggleConfirm: () => setState(
                                () => _obscureConfirm = !_obscureConfirm,
                              ),
                              optional: true,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        height: 52,
                        child: FilledButton(
                          onPressed: _saving ? null : _save,
                          child: _saving
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(s.saveProfile),
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }

  /// Same card chrome as [AddOrderScreen].
  Widget _sectionCard({required String title, required Widget child}) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.brand,
              ),
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label,
    IconData icon, {
    bool requiredField = false,
    bool phone = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        keyboardType: phone ? TextInputType.phone : TextInputType.text,
        decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
        validator: (value) {
          if (!requiredField) return null;
          return value == null || value.trim().isEmpty
              ? context.s.requiredField
              : null;
        },
      ),
    );
  }
}
