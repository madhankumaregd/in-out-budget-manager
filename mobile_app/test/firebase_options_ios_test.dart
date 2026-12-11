import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/firebase_options.dart';

void main() {
  group('DefaultFirebaseOptions iOS configuration', () {
    test('provides valid fallback project, bundle ID, and Web OAuth client ID', () {
      expect(DefaultFirebaseOptions.ios.projectId, 'in-out-budget-manager');
      expect(
        DefaultFirebaseOptions.ios.iosBundleId,
        'com.inout.budgetmanager.mobileApp',
      );
      expect(
        DefaultFirebaseOptions.webGoogleClientId,
        endsWith('.apps.googleusercontent.com'),
      );
    });
  });
}
