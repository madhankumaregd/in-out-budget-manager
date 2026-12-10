import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/core/constants/app_constants.dart';
import 'package:mobile_app/providers/auth_provider.dart';
import 'package:mobile_app/screens/main_navigation_screen.dart';

void main() {
  group('Admin Access Resolution & Revocation Logic', () {
    test('root owner always retains admin access even with minimal list', () {
      expect(
        AuthProvider.isVerifiedAdminEmail(
          email: AppConstants.defaultPrimaryAdmin,
          uid: 'root-uid',
          emailVerified: true,
          primaryAdmin: 'transferred-owner@example.com',
          authorizedAdmins: const ['other@example.com'],
        ),
        isTrue,
      );

      expect(
        AuthProvider.isVerifiedAdminEmail(
          email: 'EGDMADHANKUMAR@GMAIL.COM',
          uid: 'root-uid',
          emailVerified: true,
          authorizedAdmins: const [],
        ),
        isTrue,
      );
    });

    test('configured primaryAdmin root owner retains admin access', () {
      expect(
        AuthProvider.isVerifiedAdminEmail(
          email: 'NewRoot@Example.com',
          uid: 'uid-new-root',
          emailVerified: true,
          primaryAdmin: 'newroot@example.com',
          authorizedAdmins: const [],
        ),
        isTrue,
      );
    });

    test('granted email and granted UID resolve to admin, revoked users do not', () {
      const grantedList = [
        AppConstants.defaultPrimaryAdmin,
        'delegated@example.com',
        'uid-delegated-99',
      ];

      expect(
        AuthProvider.isVerifiedAdminEmail(
          email: 'Delegated@Example.com',
          uid: 'uid-abc',
          emailVerified: true,
          authorizedAdmins: grantedList,
        ),
        isTrue,
      );

      expect(
        AuthProvider.isVerifiedAdminEmail(
          email: 'normal@example.com',
          uid: 'UID-DELEGATED-99',
          emailVerified: true,
          authorizedAdmins: grantedList,
        ),
        isTrue,
      );

      // Once revoked from authorizedAdmins, both email and UID immediately lose access
      const revokedList = [AppConstants.defaultPrimaryAdmin];
      expect(
        AuthProvider.isVerifiedAdminEmail(
          email: 'delegated@example.com',
          uid: 'uid-abc',
          emailVerified: true,
          authorizedAdmins: revokedList,
        ),
        isFalse,
      );
      expect(
        AuthProvider.isVerifiedAdminEmail(
          email: 'normal@example.com',
          uid: 'uid-delegated-99',
          emailVerified: true,
          authorizedAdmins: revokedList,
        ),
        isFalse,
      );
    });

    test('general, unverified, and empty-credential accounts never get admin access', () {
      expect(
        AuthProvider.isVerifiedAdminEmail(
          email: 'general.user@example.com',
          uid: 'uid-general-1',
          emailVerified: true,
          authorizedAdmins: const [
            AppConstants.defaultPrimaryAdmin,
            '',
            '   ',
          ],
        ),
        isFalse,
      );

      expect(
        AuthProvider.isVerifiedAdminEmail(
          email: AppConstants.defaultPrimaryAdmin,
          uid: 'root-uid',
          emailVerified: false,
          authorizedAdmins: const [AppConstants.defaultPrimaryAdmin],
        ),
        isFalse,
      );

      expect(
        AuthProvider.isVerifiedAdminEmail(
          email: '',
          uid: '',
          emailVerified: true,
          primaryAdmin: '',
          authorizedAdmins: const ['', AppConstants.defaultPrimaryAdmin],
        ),
        isFalse,
      );
    });
  });

  group('MainTopNavTitle Admin Button Visibility Transitions', () {
    Widget buildHarness({
      required String? email,
      String? uid,
      required bool emailVerified,
      String primaryAdmin = AppConstants.defaultPrimaryAdmin,
      required List<String> authorizedAdmins,
    }) {
      final isAdmin = AuthProvider.isVerifiedAdminEmail(
        email: email,
        uid: uid,
        emailVerified: emailVerified,
        primaryAdmin: primaryAdmin,
        authorizedAdmins: authorizedAdmins,
      );

      return MaterialApp(
        home: Scaffold(
          appBar: AppBar(
            title: MainTopNavTitle(
              isDark: false,
              isCompactScreen: false,
              isAdmin: isAdmin,
              unreadNotifs: 2,
              onBrandTap: () {},
              onAdminTap: () {},
              onNotificationsTap: () {},
            ),
          ),
        ),
      );
    }

    testWidgets('hides Admin Panel button for general users and shows only notification rightmost', (tester) async {
      await tester.pumpWidget(
        buildHarness(
          email: 'common.user@example.com',
          uid: 'user-123',
          emailVerified: true,
          authorizedAdmins: const [AppConstants.defaultPrimaryAdmin],
        ),
      );

      expect(find.byKey(const ValueKey('top_admin_panel_button')), findsNothing);
      expect(find.text('Admin'), findsNothing);
      expect(find.byKey(const ValueKey('top_notification_button')), findsOneWidget);
      expect(find.byIcon(Icons.person_outline_rounded), findsNothing);
    });

    testWidgets('shows Admin Panel button when granted and removes it immediately upon revocation', (tester) async {
      await tester.pumpWidget(
        buildHarness(
          email: 'staff@example.com',
          uid: 'staff-uid',
          emailVerified: true,
          authorizedAdmins: const [
            AppConstants.defaultPrimaryAdmin,
            'staff@example.com',
          ],
        ),
      );

      expect(find.byKey(const ValueKey('top_admin_panel_button')), findsOneWidget);
      expect(find.text('Admin'), findsOneWidget);

      // Revoke staff@example.com -> button disappears immediately
      await tester.pumpWidget(
        buildHarness(
          email: 'staff@example.com',
          uid: 'staff-uid',
          emailVerified: true,
          authorizedAdmins: const [AppConstants.defaultPrimaryAdmin],
        ),
      );

      expect(find.byKey(const ValueKey('top_admin_panel_button')), findsNothing);
      expect(find.text('Admin'), findsNothing);
      expect(find.byKey(const ValueKey('top_notification_button')), findsOneWidget);
    });

    testWidgets('root owner always sees Admin Panel button', (tester) async {
      await tester.pumpWidget(
        buildHarness(
          email: AppConstants.defaultPrimaryAdmin,
          uid: 'root-uid',
          emailVerified: true,
          authorizedAdmins: const [AppConstants.defaultPrimaryAdmin],
        ),
      );

      expect(find.byKey(const ValueKey('top_admin_panel_button')), findsOneWidget);
      expect(find.byKey(const ValueKey('top_notification_button')), findsOneWidget);
    });
  });
}
