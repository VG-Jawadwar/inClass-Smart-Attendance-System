import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ai_attendance_system/providers/auth_provider.dart';
import 'package:ai_attendance_system/screens/registration/faculty_registration_screen.dart';
import 'package:ai_attendance_system/screens/registration/student_registration_flow.dart';
import 'package:ai_attendance_system/services/email_otp_service.dart';
import 'package:ai_attendance_system/widgets/email_otp_field.dart';

class _FakeEmailOtpService extends EmailOtpService {
  int sendCount = 0;
  int verifyCount = 0;
  String validToken;
  bool failSend = false;

  _FakeEmailOtpService({this.validToken = '123456'});

  @override
  Future<EmailOtpResult> sendOtp(String email) async {
    sendCount++;
    if (failSend) {
      return const EmailOtpResult(
        success: false,
        message: 'Failed to send OTP',
      );
    }
    return EmailOtpResult(success: true, verifiedEmail: email.trim());
  }

  @override
  Future<EmailOtpResult> verifyOtp({
    required String email,
    required String token,
  }) async {
    verifyCount++;
    if (token.trim() == validToken) {
      return EmailOtpResult(
        success: true,
        accessToken: 'fake_supabase_jwt_token',
        verifiedEmail: email.trim(),
      );
    }
    return const EmailOtpResult(
      success: false,
      message: 'Invalid or expired OTP. Please try again.',
    );
  }
}

Widget _wrapWithApp(Widget child) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => AuthProvider()),
    ],
    child: MaterialApp(home: child),
  );
}

void main() {
  setUpAll(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('EmailOtpService strict email validation', () {
    test('rejects empty, partial, and invalid emails', () {
      expect(EmailOtpService.isValidEmail(''), isFalse);
      expect(EmailOtpService.isValidEmail('student'), isFalse);
      expect(EmailOtpService.isValidEmail('student@'), isFalse);
      expect(EmailOtpService.isValidEmail('student@college'), isFalse);
      expect(EmailOtpService.isValidEmail('student@college.'), isFalse);
      expect(EmailOtpService.isValidEmail('stu dent@college.edu'), isFalse);
    });

    test('accepts complete valid emails', () {
      expect(EmailOtpService.isValidEmail('student@college.edu'), isTrue);
      expect(EmailOtpService.isValidEmail('dr.rajesh@vit.edu.in'), isTrue);
    });
  });

  group('EmailOtpField widget behavior', () {
    testWidgets(
      'Verify button hidden for invalid/partial email, visible for valid email, OTP boxes appear & hide on verify, email locks',
      (tester) async {
        final ctrl = TextEditingController();
        final fakeOtp = _FakeEmailOtpService(validToken: '654321');
        bool isVerified = false;
        String? capturedToken;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: StatefulBuilder(
                builder: (context, setState) {
                  return Padding(
                    padding: const EdgeInsets.all(16),
                    child: EmailOtpField(
                      controller: ctrl,
                      isVerified: isVerified,
                      otpService: fakeOtp,
                      onVerificationChanged: (v, {email, accessToken}) {
                        setState(() {
                          isVerified = v;
                          capturedToken = accessToken;
                        });
                      },
                    ),
                  );
                },
              ),
            ),
          ),
        );

        // Initially empty -> Verify button hidden
        expect(find.byKey(const Key('email_verify_button')), findsNothing);

        // Partial email -> Verify button still hidden
        await tester.enterText(
          find.byKey(const Key('registration_email_field')),
          'student@college',
        );
        await tester.pump();
        expect(find.byKey(const Key('email_verify_button')), findsNothing);

        // Complete valid email -> Verify button appears
        await tester.enterText(
          find.byKey(const Key('registration_email_field')),
          'student@college.edu',
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byKey(const Key('email_verify_button')), findsOneWidget);

        // Tap Verify -> 6 OTP boxes + Verify OTP + Resend appear
        await tester.tap(find.byKey(const Key('email_verify_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(fakeOtp.sendCount, 1);
        expect(find.byKey(const Key('otp_verification_section')), findsOneWidget);
        for (int i = 0; i < 6; i++) {
          expect(find.byKey(Key('otp_digit_$i')), findsOneWidget);
        }
        expect(find.byKey(const Key('verify_otp_button')), findsOneWidget);
        expect(find.byKey(const Key('resend_otp_button')), findsOneWidget);

        // Enter invalid OTP (paste 6 digits) -> shows error, stays unverified
        await tester.enterText(find.byKey(const Key('otp_digit_0')), '000000');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(isVerified, isFalse);
        expect(
          find.text('Invalid or expired OTP. Please try again.'),
          findsOneWidget,
        );

        // Enter valid OTP -> verifies, hides OTP section, locks email, shows badge
        await tester.enterText(find.byKey(const Key('otp_digit_0')), '654321');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(isVerified, isTrue);
        expect(capturedToken, 'fake_supabase_jwt_token');
        expect(find.byKey(const Key('otp_verification_section')), findsNothing);
        expect(find.byKey(const Key('email_verified_badge')), findsOneWidget);

        final emailField = tester.widget<TextFormField>(
          find.byKey(const Key('registration_email_field')),
        );
        expect(emailField.enabled, isFalse);

        // Tapping Change unlocks email and resets verified state
        await tester.tap(find.byKey(const Key('email_change_button')));
        await tester.pump();
        expect(isVerified, isFalse);
        final unlockedField = tester.widget<TextFormField>(
          find.byKey(const Key('registration_email_field')),
        );
        expect(unlockedField.enabled, isTrue);
      },
    );
  });

  group('Phase 1 -> Phase 2 Registration Gates', () {
    testWidgets(
      'StudentRegistrationFlow validates fields, blocks unverified email, and allows verified progression',
      (tester) async {
        final fakeOtp = _FakeEmailOtpService(validToken: '123456');

        await tester.pumpWidget(
          _wrapWithApp(
            StudentRegistrationFlow(
              emailOtpService: fakeOtp,
              skipDatabaseCheck: true,
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        // Empty submit triggers existing form validation
        await tester.tap(find.text('Continue'));
        await tester.pump();
        expect(find.text('Please enter your full name'), findsOneWidget);
        expect(find.text('Personal & Academic'), findsOneWidget);

        // Fill valid Phase 1 fields WITHOUT verifying email
        await tester.enterText(find.byType(TextFormField).at(0), 'Vaibhav Test');
        await tester.enterText(find.byType(TextFormField).at(1), '113');
        await tester.enterText(
          find.byKey(const Key('registration_email_field')),
          'vaibhav@college.edu',
        );
        await tester.enterText(find.byType(TextFormField).at(3), '9876543210');
        await tester.pump();

        // Attempt Continue while unverified -> blocked on Phase 1
        await tester.tap(find.text('Continue'));
        await tester.pump();
        expect(
          find.text('Please verify your email to continue'),
          findsWidgets,
        );
        expect(find.text('Personal & Academic'), findsOneWidget);

        // Verify email via 6-digit OTP
        await tester.pump(const Duration(milliseconds: 300));
        await tester.ensureVisible(find.byKey(const Key('email_verify_button')));
        await tester.tap(find.byKey(const Key('email_verify_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        await tester.ensureVisible(find.byKey(const Key('otp_digit_0')));
        await tester.enterText(find.byKey(const Key('otp_digit_0')), '123456');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byKey(const Key('email_verified_badge')), findsOneWidget);

        // Dismiss snackbar before tapping Continue again
        ScaffoldMessenger.of(
          tester.element(find.byType(StudentRegistrationFlow)),
        ).removeCurrentSnackBar();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // Continue now progresses to Phase 2 (Face Registration)
        await tester.tap(find.text('Continue'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Personal & Academic'), findsNothing);
      },
    );

    testWidgets(
      'FacultyRegistrationScreen blocks unverified email submission',
      (tester) async {
        final fakeOtp = _FakeEmailOtpService(validToken: '123456');

        await tester.pumpWidget(
          _wrapWithApp(FacultyRegistrationScreen(emailOtpService: fakeOtp)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        // Fill text fields (Name, Faculty ID, Email, Password, Mobile, Designation; Department is a dropdown)
        await tester.enterText(find.byType(TextFormField).at(0), 'Dr. Rajesh');
        await tester.enterText(find.byType(TextFormField).at(1), 'FAC-102');
        await tester.enterText(
          find.byKey(const Key('registration_email_field')),
          'rajesh@college.edu',
        );
        await tester.enterText(find.byType(TextFormField).at(3), 'Pass@123');
        await tester.enterText(find.byType(TextFormField).at(4), '9876543210');
        await tester.enterText(find.byType(TextFormField).at(5), 'Professor');
        await tester.pump();

        // Tap Complete Registration without verifying email -> blocked with message
        final submitBtn = find.text('Complete Registration');
        await tester.ensureVisible(submitBtn);
        await tester.tap(submitBtn);
        await tester.pump();

        expect(
          find.text('Please verify your email to continue'),
          findsWidgets,
        );
        // Drain any background MongoDB retry timers from _loadSubjects
        await tester.pump(const Duration(seconds: 2));
      },
    );
  });
}
