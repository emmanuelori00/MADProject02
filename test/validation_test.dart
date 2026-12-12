import 'package:flutter_test/flutter_test.dart';
import 'package:stepquest/validation.dart';

void main() {
  test('Email rejects missing parts and spaces', () {
    for (final email in ['', 'name', '@example.com', 'a@', 'a b@example.com']) {
      expect(validateEmail(email), isNotNull);
    }
    expect(validateEmail(' player@example.com '), isNull);
  });
  test('Registration needs six password characters', () {
    expect(validatePassword('', registering: true), isNotNull);
    expect(validatePassword('12345', registering: true), isNotNull);
    expect(validatePassword('123456', registering: true), isNull);
    expect(validatePassword('short'), isNull);
  });
  test('Character names have one to twenty characters', () {
    expect(validateCharacterName('   '), isNotNull);
    expect(validateCharacterName('a' * 21), isNotNull);
    expect(validateCharacterName('one\ntwo'), isNotNull);
    expect(validateCharacterName('one\ttwo'), isNotNull);
    expect(validateCharacterName('a'), isNull);
    expect(validateCharacterName('a' * 20), isNull);
    expect(validateCharacterName('  Walker  '), isNull);
  });
}
