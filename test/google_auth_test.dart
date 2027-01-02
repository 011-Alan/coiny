import 'package:coiny/core/auth/google_id_token_provider.dart';
import 'package:coiny/core/auth/pkce.dart';
import 'package:coiny/core/config/api_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('RFC 7636 PKCE S256 & OAuth state', () {
    test('matches official RFC 7636 Appendix B SHA-256 S256 vector', () {
      const verifier = 'dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk';
      const expectedChallenge = 'E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM';
      expect(PkcePair.computeS256Challenge(verifier), expectedChallenge);
    });

    test('generates unique high-entropy verifier, challenge, and state', () {
      final a = PkcePair.generate();
      final b = PkcePair.generate();
      expect(a.codeVerifier.length, greaterThanOrEqualTo(43));
      expect(a.codeChallenge, PkcePair.computeS256Challenge(a.codeVerifier));
      expect(a.state.length, greaterThanOrEqualTo(32));
      expect(a.codeVerifier, isNot(b.codeVerifier));
      expect(a.state, isNot(b.state));
      expect(PkcePair.constantTimeEquals(a.state, a.state), isTrue);
      expect(PkcePair.constantTimeEquals(a.state, b.state), isFalse);
    });
  });

  group('ApiConfig & ConfiguredGoogleIdTokenProvider', () {
    test('resolves platform-specific Google Client IDs with legacy fallback', () {
      const specific = ApiConfig(
        googleWebClientId: 'web-id.apps.googleusercontent.com',
        googleWindowsClientId: 'win-id.apps.googleusercontent.com',
      );
      expect(
        specific.effectiveGoogleWebClientId,
        'web-id.apps.googleusercontent.com',
      );
      expect(
        specific.effectiveGoogleWindowsClientId,
        'win-id.apps.googleusercontent.com',
      );

      const fallback = ApiConfig(
        googleClientId: 'legacy-id.apps.googleusercontent.com',
      );
      expect(
        fallback.effectiveGoogleWebClientId,
        'legacy-id.apps.googleusercontent.com',
      );
      expect(
        fallback.effectiveGoogleWindowsClientId,
        'legacy-id.apps.googleusercontent.com',
      );
    });

    test('throws descriptive GoogleSignInConfigException when unconfigured', () async {
      final provider = ConfiguredGoogleIdTokenProvider(
        config: const ApiConfig(
          googleClientId: '',
          googleWebClientId: '',
          googleWindowsClientId: '',
        ),
      );
      expect(provider.isConfigured, isFalse);
      await expectLater(
        provider.acquireIdToken(),
        throwsA(isA<GoogleSignInConfigException>()),
      );
    });
  });
}
