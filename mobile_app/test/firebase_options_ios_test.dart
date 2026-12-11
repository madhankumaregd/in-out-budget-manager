import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/firebase_options.dart';

void main() {
  group('DefaultFirebaseOptions iOS configuration', () {
    test('provides valid project, bundle ID, iOS OAuth client ID, and Web client ID', () {
      expect(DefaultFirebaseOptions.ios.projectId, 'in-out-budget-manager');
      expect(
        DefaultFirebaseOptions.ios.appId,
        '1:261710938232:ios:4e1842cb54b387e821ad8d',
      );
      expect(
        DefaultFirebaseOptions.ios.iosBundleId,
        'com.inout.budgetmanager.mobileApp',
      );
      expect(
        DefaultFirebaseOptions.iosGoogleClientId,
        '261710938232-rqjmptee9g6l17noqpd05jsusm6c44ie.apps.googleusercontent.com',
      );
      expect(
        DefaultFirebaseOptions.webGoogleClientId,
        endsWith('.apps.googleusercontent.com'),
      );
    });
  });
}
