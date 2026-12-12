const characterStyles = ['Walker', 'Explorer', 'Runner'];

String? validateEmail(String? value) {
  final email = (value ?? '').trim();
  if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
    return 'Enter a valid email.';
  }
  return null;
}

String? validatePassword(String? value, {bool registering = false}) {
  if (value == null || value.isEmpty) return 'Enter your password.';
  if (registering && value.length < 6) return 'Use at least 6 characters.';
  return null;
}

String? validateCharacterName(String? value) {
  final name = (value ?? '').trim();
  if (name.isEmpty) return 'Enter a character name.';
  if (name.runes.length > 20) return 'Use 20 characters or less.';
  if (RegExp(r'[\r\n\t]').hasMatch(name)) return 'Use one line for the name.';
  return null;
}
