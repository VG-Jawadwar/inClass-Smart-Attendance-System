import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ai_attendance_system/config/app_config.dart';
import 'package:ai_attendance_system/models/session_model.dart';
import 'package:ai_attendance_system/models/user_model.dart';
import 'package:ai_attendance_system/providers/ai_chat_provider.dart';
import 'package:ai_attendance_system/providers/auth_provider.dart';
import 'package:ai_attendance_system/screens/auth/faculty_login_screen.dart';
import 'package:ai_attendance_system/screens/auth/student_login_screen.dart';
import 'package:ai_attendance_system/screens/shared/ai_assistant_screen.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('AppConfig uses inClass app name and Koko agent name', () {
    expect(AppConfig.appName, 'inClass');
    expect(AppConfig.agentName, 'Koko');
    expect(AppConfig.departments, const [
      'Computer Engineering',
      'Information Technology',
      'AI & Data Science',
      'Electronics & Telecommunication',
      'Mechanical Engineering',
      'Civil Engineering',
      'Electrical Engineering',
      'Chemical Engineering',
      'Instrumentation Engineering',
    ]);
    expect(
      AttendanceSessionModel.normalizeDepartment('AI & DS', AppConfig.departments),
      'AI & Data Science',
    );
    expect(
      AttendanceSessionModel.normalizeDepartment('ENTC', AppConfig.departments),
      'Electronics & Telecommunication',
    );
    expect(
      AttendanceSessionModel.normalizeDepartment('computer', AppConfig.departments),
      'Computer Engineering',
    );
  });

  testWidgets('StudentLoginScreen enforces email ID instead of roll number',
      (tester) async {
    final auth = AuthProvider();
    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: const MaterialApp(home: StudentLoginScreen()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('COLLEGE EMAIL ID'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, '113');
    await tester.enterText(find.byType(TextFormField).last, 'Vaibhav');
    await tester.tap(find.text('Sign In').last);
    await tester.pump();

    expect(find.text('Please enter a valid email address'), findsOneWidget);
  });

  testWidgets('FacultyLoginScreen enforces email ID instead of faculty ID',
      (tester) async {
    final auth = AuthProvider();
    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: const MaterialApp(home: FacultyLoginScreen()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('FACULTY EMAIL ID'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, 'FAC-504');
    await tester.enterText(find.byType(TextFormField).last, 'Vaibhav');
    await tester.tap(find.text('Sign In as Faculty'));
    await tester.pump();

    expect(find.text('Please enter a valid email address'), findsOneWidget);
  });

  testWidgets('AiAssistantScreen displays Koko and single-line greeting for student and faculty',
      (tester) async {
    final auth = AuthProvider();
    await tester.pump(const Duration(milliseconds: 50));
    auth.setCurrentUser(
      UserModel(
        id: 'STU-113',
        name: 'Vaibhav Jawadwar',
        email: 'pqr@gmail.com',
        mobile: '6494949946',
        role: UserRole.student,
      ),
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<AiChatProvider>(
              create: (_) => AiChatProvider()),
        ],
        child: const MaterialApp(home: AiAssistantScreen()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Koko'), findsOneWidget);
    final studentGreetingFinder =
        find.text("Hi Vaibhav! I'm Koko, your attendance buddy.");
    expect(studentGreetingFinder, findsOneWidget);
    expect(tester.widget<Text>(studentGreetingFinder).maxLines, 1);

    auth.setCurrentUser(
      UserModel(
        id: 'FAC-504',
        facultyId: 'FAC-504',
        name: 'Prof. Sharma',
        email: 'a@gmail.com',
        mobile: '6458188646',
        role: UserRole.faculty,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final facultyGreetingFinder =
        find.text("Hello Prof.! I'm Koko, your class assistant.");
    expect(facultyGreetingFinder, findsOneWidget);
    expect(tester.widget<Text>(facultyGreetingFinder).maxLines, 1);
    await tester.pump(const Duration(seconds: 1));
  });
}
