import 'package:flutter_test/flutter_test.dart';
import 'package:tawsila/core/utils/otp_crypto.dart';
import 'package:tawsila/core/utils/validators.dart';

void main() {
  group('E-mail et mot de passe (F-02)', () {
    test('e-mail', () {
      expect(Validators.email(''), isNotNull);
      expect(Validators.email('abc'), isNotNull);
      expect(Validators.email('a@b.tn'), isNull);
      expect(Validators.email('  eya@exemple.com '), isNull);
    });

    test('mot de passe', () {
      expect(Validators.password('court1'), isNotNull);
      expect(Validators.password('sanschiffre'), isNotNull);
      expect(Validators.password('12345678'), isNotNull);
      expect(Validators.password('tawsila2026'), isNull);
      expect(Validators.confirmPassword('a', 'b'), isNotNull);
      expect(Validators.confirmPassword('abc', 'abc'), isNull);
    });
  });

  group('Profil (F-03)', () {
    test('noms', () {
      expect(Validators.name(''), isNotNull);
      expect(Validators.name('A'), isNotNull);
      expect(Validators.name('Dhikra'), isNull);
      expect(Validators.name('Ben Salah-Trabelsi'), isNull);
      expect(Validators.name('Eya123'), isNotNull);
    });

    test('téléphone tunisien', () {
      expect(Validators.normalizePhone('22 123 456'), '+21622123456');
      expect(Validators.normalizePhone('+216 98-765-432'), '+21698765432');
      expect(Validators.normalizePhone('0021655123456'), '+21655123456');
      expect(Validators.normalizePhone('12345678'), isNull);
      expect(Validators.normalizePhone('2212345'), isNull);
      expect(Validators.phone(''), isNotNull);
      expect(Validators.phone('50 000 000'), isNull);
    });
  });

  group('Trajet (F-07)', () {
    test('places', () {
      expect(Validators.seats('0'), isNotNull);
      expect(Validators.seats('-1'), isNotNull);
      expect(Validators.seats('9'), isNotNull);
      expect(Validators.seats('3'), isNull);
    });

    test('contribution en TND', () {
      expect(Validators.price(''), isNotNull);
      expect(Validators.price('-5'), isNotNull);
      expect(Validators.price('abc'), isNotNull);
      expect(Validators.price('12.345'), isNotNull);
      expect(Validators.price('0'), isNull);
      expect(Validators.price('12,50'), isNull);
      expect(Validators.parsePrice('12,5'), 12.5);
    });

    test('code de départ', () {
      expect(Validators.departureCode(''), isNotNull);
      expect(Validators.departureCode('ABC'), isNotNull);
      expect(Validators.departureCode('abc234'), isNull);
    });

    test('crypto OTP SHA-256 locale (Spark)', () {
      expect(
        OtpCrypto.sha256Hex('abc'),
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      );
      final code = OtpCrypto.generateCode();
      expect(code.length, 6);
      final salt = OtpCrypto.newSalt();
      final hash = OtpCrypto.hashOtp(code, salt);
      expect(OtpCrypto.verify(code.toLowerCase(), salt, hash), isTrue);
      expect(OtpCrypto.verify('WRONG1', salt, hash), isFalse);
    });
  });
}
