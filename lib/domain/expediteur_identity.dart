// Legal id an expéditeur may store: CIN (person) or matricule fiscal (business).
// Exactly one. Mirrors web `domain/expediteur-identity.ts`.

enum IdentityKind { cin, matriculeFiscal }

extension IdentityKindApi on IdentityKind {
  String get apiValue => switch (this) {
        IdentityKind.cin => 'cin',
        IdentityKind.matriculeFiscal => 'matricule_fiscal',
      };
}

IdentityKind? identityKindFromApi(String? raw) {
  final value = raw?.trim() ?? '';
  if (value == 'cin') return IdentityKind.cin;
  if (value == 'matricule_fiscal') return IdentityKind.matriculeFiscal;
  return null;
}

class ExpediteurIdentity {
  const ExpediteurIdentity({required this.kind, required this.value});

  final IdentityKind kind;
  final String value;
}

class IdentityIssue {
  const IdentityIssue({required this.field, required this.message});

  final String field; // 'kind' | 'value'
  final String message;
}

class IdentityParseResult {
  const IdentityParseResult._({
    required this.ok,
    this.identity,
    this.issues = const [],
  });

  factory IdentityParseResult.ok(ExpediteurIdentity? identity) =>
      IdentityParseResult._(ok: true, identity: identity);

  factory IdentityParseResult.fail(List<IdentityIssue> issues) =>
      IdentityParseResult._(ok: false, issues: issues);

  final bool ok;
  final ExpediteurIdentity? identity;
  final List<IdentityIssue> issues;
}

final _cin = RegExp(r'^\d{8}$');
final _matriculeFiscal = RegExp(r'^[0-9A-Za-z][0-9A-Za-z/.-]{2,62}$');

/// Normalize and validate a profile identity. Blank kind+value clears it.
IdentityParseResult parseExpediteurIdentity({
  String? kind,
  String? value,
}) {
  final kindRaw = (kind ?? '').trim();
  final valueRaw = (value ?? '').trim();

  if (kindRaw.isEmpty && valueRaw.isEmpty) {
    return IdentityParseResult.ok(null);
  }

  final issues = <IdentityIssue>[];
  final parsedKind = identityKindFromApi(kindRaw);
  if (parsedKind == null) {
    issues.add(
      const IdentityIssue(
        field: 'kind',
        message: 'Choisissez CIN ou matricule fiscal',
      ),
    );
  }
  if (valueRaw.isEmpty) {
    issues.add(
      const IdentityIssue(
        field: 'value',
        message: 'Le numéro est obligatoire',
      ),
    );
  } else if (kindRaw == 'cin' && !_cin.hasMatch(valueRaw)) {
    issues.add(
      const IdentityIssue(
        field: 'value',
        message: 'CIN invalide (8 chiffres)',
      ),
    );
  } else if (kindRaw == 'matricule_fiscal') {
    final compact = valueRaw.replaceAll(RegExp(r'\s+'), '');
    if (!_matriculeFiscal.hasMatch(compact) || compact.length > 64) {
      issues.add(
        const IdentityIssue(
          field: 'value',
          message: 'Matricule fiscal invalide',
        ),
      );
    }
  }

  if (issues.isNotEmpty || parsedKind == null) {
    return IdentityParseResult.fail(issues);
  }

  final normalized = parsedKind == IdentityKind.matriculeFiscal
      ? valueRaw.replaceAll(RegExp(r'\s+'), '')
      : valueRaw;
  return IdentityParseResult.ok(
    ExpediteurIdentity(kind: parsedKind, value: normalized),
  );
}

/// BL / circuit sheet: matricule fiscal under the name; CIN never printed.
String formatExpediteurForCircuit(
  String name,
  ExpediteurIdentity? identity,
) {
  final label = name.trim().isEmpty ? 'Expéditeur' : name.trim();
  if (identity?.kind == IdentityKind.matriculeFiscal &&
      identity!.value.trim().isNotEmpty) {
    return '$label\nMF ${identity.value.trim()}';
  }
  return label;
}
