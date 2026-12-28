import 'package:allo_coursier_app/domain/client_phones.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('keeps a single client number', () {
    expect(joinClientPhones('22111333', ''), '22111333');
  });

  test('joins an optional second number', () {
    expect(joinClientPhones('22111333', '98765432'), '22111333 / 98765432');
    expect(joinClientPhones('22111333', '22 111 333'), '22111333');
  });

  test('accepts a Tunisian-length number and rejects a short one', () {
    expect(isClientPhone('22111333'), isTrue);
    expect(isClientPhone('123'), isFalse);
    expect(isClientPhone(''), isFalse);
  });

  test('counts digits, not spaces, and accepts a stored pair', () {
    expect(isClientPhone('22 111 333'), isTrue);
    expect(isClientPhone('+216 12 345 678'), isTrue);
    expect(isClientPhone('12 34 56'), isFalse);
    expect(isClientPhone('   '), isFalse);
    expect(isClientPhoneOrPair('22111333 / 98765432'), isTrue);
    expect(isClientPhoneOrPair('22111333 / 12 34 56'), isFalse);
  });

  test('splits a stored pair into two callable numbers', () {
    expect(splitClientPhones('22111333 / 98765432'), ['22111333', '98765432']);
    expect(splitClientPhones('22111333, 98765432'), ['22111333', '98765432']);
    expect(splitClientPhones('22111333'), ['22111333']);
    expect(dialableClientPhone('22 111 333'), '22111333');
  });
}
