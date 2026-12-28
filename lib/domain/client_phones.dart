final _clientPhone = RegExp(r'^\+?\d{8,15}$');
final _phoneSeparators = RegExp(r'[/|,;]+');

bool isClientPhone(String value) {
  final compact = value.replaceAll(RegExp(r'\s'), '');
  return _clientPhone.hasMatch(compact);
}

/// One number, or two numbers stored with `/`, `,`, `|` or `;`.
bool isClientPhoneOrPair(String value) {
  final parts = splitClientPhones(value);
  if (parts.length == 1) return isClientPhone(parts.first);
  if (parts.length != 2) return false;
  return isClientPhone(parts[0]) && isClientPhone(parts[1]);
}

String joinClientPhones(String first, String second) {
  final primary = first.trim();
  final extra = second.trim();
  if (extra.isEmpty) return primary;
  final extraDigits = dialableClientPhone(extra);
  final alreadyPresent = splitClientPhones(primary)
      .any((part) => dialableClientPhone(part) == extraDigits);
  if (alreadyPresent || dialableClientPhone(primary) == extraDigits) {
    return primary;
  }
  return '$primary / $extra';
}

List<String> splitClientPhones(String value) {
  return value
      .split(_phoneSeparators)
      .map((part) => part.trim())
      .where((part) => part.isNotEmpty)
      .toList();
}

String dialableClientPhone(String value) {
  return value.replaceAll(RegExp(r'[^\d+]'), '');
}
