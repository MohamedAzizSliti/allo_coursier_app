import '../domain/expediteur_identity.dart';

/// Immutable user model matching the API schema.
///
/// IDs are numeric strings (e.g. `"203"`). Extra GET keys are kept in [extra]
/// so they are not dropped.
class UserModel {
  final String id;
  final String? uid;
  final String email;
  final String name;
  final String role;
  final String? phone;
  final String? address;
  final String? city;
  final String? gouvernorat;
  final String? company;
  final String? cin;
  final IdentityKind? identityKind;
  final String? identityValue;
  final String? createdAt;
  final double montantDisponible;
  /// Net already paid out to this expéditeur (from `GET /auth/me`).
  final double montantPaye;
  /// Net remaining on delivered unpaid/partial colis (from `GET /auth/me`).
  final double montantReste;
  final String? vehicleId;
  final bool mustChangePassword;
  final bool active;
  final Map<String, dynamic> extra;

  const UserModel({
    required this.id,
    this.uid,
    required this.email,
    required this.name,
    required this.role,
    this.phone,
    this.address,
    this.city,
    this.gouvernorat,
    this.company,
    this.cin,
    this.identityKind,
    this.identityValue,
    this.createdAt,
    this.montantDisponible = 0,
    this.montantPaye = 0,
    this.montantReste = 0,
    this.vehicleId,
    this.mustChangePassword = false,
    this.active = true,
    this.extra = const {},
  });

  ExpediteurIdentity? get identity {
    final kind = identityKind;
    final value = identityValue?.trim();
    if (kind == null || value == null || value.isEmpty) return null;
    return ExpediteurIdentity(kind: kind, value: value);
  }

  /// Display line for profile cards (CIN or MF value).
  String? get identityDisplay {
    final current = identity;
    if (current != null) return current.value;
    if (!_blank(cin)) return cin!.trim();
    return null;
  }

  bool get banned => !active;

  Set<String> get identityIds => {
        if (id.trim().isNotEmpty) id.trim(),
        if (uid != null && uid!.trim().isNotEmpty) uid!.trim(),
      };

  bool get needsCompletion {
    if (role != 'business_client') return false;
    return _blank(phone) ||
        _blank(address) ||
        _blank(city) ||
        _blank(gouvernorat);
  }

  static bool _blank(String? value) => value == null || value.trim().isEmpty;

  static double? _num(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString().trim());
  }

  static String? _read(Map<String, dynamic> json, List<String> keys) {
    for (final key in keys) {
      final value = json[key];
      if (value == null) continue;
      final text = value.toString().trim();
      if (text.isNotEmpty && text != 'null') return text;
    }
    return null;
  }

  factory UserModel.fromJson(Map<String, dynamic> json) {
    final nested = json['user'];
    if (nested is Map &&
        json['id'] == null &&
        json['uid'] == null &&
        json['role'] == null) {
      return UserModel.fromJson(Map<String, dynamic>.from(nested));
    }
    const known = {
      'id',
      'uid',
      'email',
      'name',
      'role',
      'phone',
      'address',
      'city',
      'ville',
      'gouvernorat',
      'governorate',
      'company',
      'societe',
      'cin',
      'matricule_fiscale',
      'matricule_fiscal',
      'identity_kind',
      'identityKind',
      'identity_value',
      'identityValue',
      'created_at',
      'createdAt',
      'montant_disponible',
      'montantDisponible',
      'montant_paye',
      'montantPaye',
      'montant_reste',
      'montantReste',
      'fcm_token',
      'vehicleId',
      'vehicle_id',
      'must_change_password',
      'mustChangePassword',
      'active',
      'banned',
    };
    final extra = <String, dynamic>{};
    json.forEach((key, value) {
      if (!known.contains(key) && value != null) extra[key] = value;
    });

    return UserModel(
      id: json['id']?.toString() ?? json['uid']?.toString() ?? '',
      uid: json['uid']?.toString(),
      email: json['email'] as String? ?? '',
      name: json['name'] as String? ?? '',
      role: json['role'] as String? ?? '',
      phone: _read(json, ['phone', 'telephone']),
      address: _read(json, ['address', 'adresse']),
      city: _read(json, ['city', 'ville']),
      gouvernorat: _read(json, ['gouvernorat', 'governorate']),
      company: _read(json, ['company', 'societe']),
      cin: _read(json, ['cin', 'matricule_fiscale', 'matricule_fiscal']),
      identityKind: _identityKindFromJson(json),
      identityValue: _identityValueFromJson(json),
      createdAt: _read(json, ['created_at', 'createdAt']),
      montantDisponible: _num(json['montant_disponible']) ??
          _num(json['montantDisponible']) ??
          0.0,
      montantPaye: _num(json['montant_paye']) ?? _num(json['montantPaye']) ?? 0.0,
      montantReste: _num(json['montant_reste']) ?? _num(json['montantReste']) ?? 0.0,
      vehicleId: _read(json, ['vehicleId', 'vehicle_id']),
      mustChangePassword: json['must_change_password'] == true ||
          json['mustChangePassword'] == true,
      active: json['active'] == false || json['banned'] == true ? false : true,
      extra: extra,
    );
  }

  static IdentityKind? _identityKindFromJson(Map<String, dynamic> json) {
    final kind = identityKindFromApi(
      _read(json, ['identity_kind', 'identityKind']),
    );
    if (kind != null) return kind;
    if (_read(json, ['matricule_fiscal', 'matricule_fiscale']) != null) {
      return IdentityKind.matriculeFiscal;
    }
    final legacy = _read(json, ['cin']);
    if (legacy == null) return null;
    // Infer when API only exposes a legacy `cin` column.
    if (RegExp(r'^\d{8}$').hasMatch(legacy)) return IdentityKind.cin;
    return IdentityKind.matriculeFiscal;
  }

  static String? _identityValueFromJson(Map<String, dynamic> json) {
    final explicit = _read(json, ['identity_value', 'identityValue']);
    if (explicit != null) return explicit;
    return _read(json, ['cin', 'matricule_fiscal', 'matricule_fiscale']);
  }

  UserModel copyWith({
    String? phone,
    String? address,
    String? city,
    String? gouvernorat,
    String? company,
    String? cin,
    IdentityKind? identityKind,
    String? identityValue,
    bool clearIdentity = false,
    double? montantPaye,
    double? montantReste,
    bool? mustChangePassword,
    bool? active,
  }) {
    return UserModel(
      id: id,
      uid: uid,
      email: email,
      name: name,
      role: role,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      city: city ?? this.city,
      gouvernorat: gouvernorat ?? this.gouvernorat,
      company: company ?? this.company,
      cin: cin ?? this.cin,
      identityKind: clearIdentity ? null : (identityKind ?? this.identityKind),
      identityValue:
          clearIdentity ? null : (identityValue ?? this.identityValue),
      createdAt: createdAt,
      montantDisponible: montantDisponible,
      montantPaye: montantPaye ?? this.montantPaye,
      montantReste: montantReste ?? this.montantReste,
      vehicleId: vehicleId,
      mustChangePassword: mustChangePassword ?? this.mustChangePassword,
      active: active ?? this.active,
      extra: extra,
    );
  }

  UserModel mergedWith(UserModel other) {
    String pick(String a, String b) => a.trim().isNotEmpty ? a : b;
    String? pickN(String? a, String? b) {
      if (a != null && a.trim().isNotEmpty) return a;
      if (b != null && b.trim().isNotEmpty) return b;
      return a ?? b;
    }

    return UserModel(
      id: pick(id, other.id),
      uid: pickN(uid, other.uid),
      email: pick(email, other.email),
      name: pick(name, other.name),
      role: pick(role, other.role),
      phone: pickN(phone, other.phone),
      address: pickN(address, other.address),
      city: pickN(city, other.city),
      gouvernorat: pickN(gouvernorat, other.gouvernorat),
      company: pickN(company, other.company),
      cin: pickN(cin, other.cin),
      identityKind: identityKind ?? other.identityKind,
      identityValue: pickN(identityValue, other.identityValue),
      createdAt: pickN(createdAt, other.createdAt),
      montantDisponible:
          montantDisponible != 0 ? montantDisponible : other.montantDisponible,
      montantPaye: montantPaye != 0 ? montantPaye : other.montantPaye,
      montantReste: montantReste != 0 ? montantReste : other.montantReste,
      vehicleId: pickN(vehicleId, other.vehicleId),
      mustChangePassword: mustChangePassword || other.mustChangePassword,
      active: active && other.active,
      extra: {...other.extra, ...extra},
    );
  }

  /// When [clearIdentity] is true, sends null identity fields so the API clears them.
  Map<String, dynamic> toProfileBody({bool clearIdentity = false}) {
    final digits = _tunisianPhone(phone);
    final body = <String, dynamic>{
      if (digits != null) 'phone': digits,
      if (!_blank(address)) 'address': address!.trim(),
      if (!_blank(city)) 'city': city!.trim(),
      if (!_blank(gouvernorat)) 'gouvernorat': gouvernorat!.trim(),
      if (!_blank(company)) 'company': company!.trim(),
    };
    final kind = identityKind;
    final value = identityValue?.trim() ?? '';
    if (clearIdentity || (kind == null && _blank(identityValue) && _blank(cin))) {
      body['identity_kind'] = null;
      body['identity_value'] = null;
    } else if (kind != null && value.isNotEmpty) {
      body['identity_kind'] = kind.apiValue;
      body['identity_value'] = value;
    } else if (!_blank(cin)) {
      // Legacy fallback when kind was never set.
      body['cin'] = cin!.trim();
    }
    return body;
  }

  /// 8-digit Tunisian mobile (same rule as web `tunisianPhone`).
  static String? _tunisianPhone(String? raw) {
    if (raw == null) return null;
    for (final part in raw.split(RegExp(r'[/,;|]'))) {
      var digits = part.replaceAll(RegExp(r'\D'), '');
      if (digits.startsWith('00216') && digits.length == 13) {
        digits = digits.substring(5);
      } else if (digits.startsWith('216') && digits.length == 11) {
        digits = digits.substring(3);
      }
      if (RegExp(r'^[2-9]\d{7}$').hasMatch(digits)) return digits;
    }
    return null;
  }

  Map<String, dynamic> toLocalCard() {
    return {
      if (id.trim().isNotEmpty) 'id': id,
      if (name.trim().isNotEmpty) 'name': name,
      if (email.trim().isNotEmpty) 'email': email,
      if (role.trim().isNotEmpty) 'role': role,
      ...toProfileBody(),
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is UserModel && other.id == id);

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'UserModel(id: $id, name: $name, role: $role)';
}
