import 'package:flutter_test/flutter_test.dart';

import 'package:app_flutter_ringaroos/Utils/validators.dart';

void main() {
  test('required', () {
    expect(Validators.required(null, 'Name'), 'Name is required');
    expect(Validators.required('   ', 'Name'), 'Name is required');
    expect(Validators.required('a', 'Name'), isNull);
  });

  test('selection', () {
    expect(Validators.selection(null, 'age'), 'Please select your age');
    expect(Validators.selection(25, 'age'), isNull);
  });

  test('name', () {
    expect(Validators.name('', 'First name'), 'First name is required');
    expect(Validators.name('A', 'First name'), isNotNull);
    expect(Validators.name('J0hn', 'First name'), isNotNull);
    expect(Validators.name("Mary-Jane O'Neil", 'First name'), isNull);
  });

  test('email', () {
    expect(Validators.email(''), 'Email is required');
    expect(Validators.email('abc'), isNotNull);
    expect(Validators.email('abc@site'), isNotNull);
    expect(Validators.email('a.b+tag@mail.example.com'), isNull);
  });

  test('phone', () {
    expect(Validators.phone(''), 'Phone number is required');
    expect(Validators.phone('12345'), isNotNull);
    expect(Validators.phone('12345abc'), isNotNull);
    expect(Validators.phone('4165550123'), isNull);
    expect(Validators.phone('1234567890123456'), isNotNull);
  });

  test('emailOrPhone', () {
    expect(Validators.emailOrPhone(''), isNotNull);
    expect(Validators.emailOrPhone('not valid'), isNotNull);
    expect(Validators.emailOrPhone('me@mail.com'), isNull);
    expect(Validators.emailOrPhone('4165550123'), isNull);
  });

  test('newPassword', () {
    expect(Validators.newPassword(''), 'Password is required');
    expect(Validators.newPassword('abc123'), isNotNull);
    expect(Validators.newPassword('abcdefgh'), isNotNull);
    expect(Validators.newPassword('12345678'), isNotNull);
    expect(Validators.newPassword('abcd1234'), isNull);
  });

  test('confirmPassword', () {
    expect(Validators.confirmPassword('', 'abcd1234'), isNotNull);
    expect(Validators.confirmPassword('abcd12345', 'abcd1234'), isNotNull);
    expect(Validators.confirmPassword('abcd1234', 'abcd1234'), isNull);
  });
}
