import 'package:allo_coursier_app/domain/expediteur_identity.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parseExpediteurIdentity', () {
    test('blank kind and value clears identity', () {
      final parsed = parseExpediteurIdentity(kind: '', value: '');
      expect(parsed.ok, isTrue);
      expect(parsed.identity, isNull);
      expect(parsed.issues, isEmpty);
    });

    test('accepts 8-digit CIN', () {
      final parsed = parseExpediteurIdentity(kind: 'cin', value: '12345678');
      expect(parsed.ok, isTrue);
      expect(parsed.identity?.kind, IdentityKind.cin);
      expect(parsed.identity?.value, '12345678');
    });

    test('rejects invalid CIN', () {
      final parsed = parseExpediteurIdentity(kind: 'cin', value: '123');
      expect(parsed.ok, isFalse);
      expect(parsed.issues.any((i) => i.field == 'value'), isTrue);
    });

    test('strips spaces from matricule fiscal', () {
      final parsed = parseExpediteurIdentity(
        kind: 'matricule_fiscal',
        value: '175 4935/P/A/C/000',
      );
      expect(parsed.ok, isTrue);
      expect(parsed.identity?.kind, IdentityKind.matriculeFiscal);
      expect(parsed.identity?.value, '1754935/P/A/C/000');
    });

    test('requires kind when value present', () {
      final parsed = parseExpediteurIdentity(kind: '', value: '12345678');
      expect(parsed.ok, isFalse);
      expect(parsed.issues.any((i) => i.field == 'kind'), isTrue);
    });
  });

  group('formatExpediteurForCircuit', () {
    test('prints MF only for matricule fiscal', () {
      expect(
        formatExpediteurForCircuit(
          'Shop',
          const ExpediteurIdentity(
            kind: IdentityKind.matriculeFiscal,
            value: '1754935/P',
          ),
        ),
        'Shop\nMF 1754935/P',
      );
      expect(
        formatExpediteurForCircuit(
          'Person',
          const ExpediteurIdentity(kind: IdentityKind.cin, value: '12345678'),
        ),
        'Person',
      );
    });
  });
}
