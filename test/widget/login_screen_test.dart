import 'package:aristo_billing/features/auth/presentation/auth_screens.dart';
import 'package:aristo_billing/features/settings/presentation/account_screens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('login validates required fields before calling the API', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: LoginScreen())));
    await tester.tap(find.text('Log in'));
    await tester.pump();
    expect(find.text('Email is required'), findsOneWidget);
    expect(find.text('Password is required'), findsOneWidget);
  });

  testWidgets('register checks password confirmation', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: RegisterScreen())));
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(4), 'abc12345');
    await tester.enterText(fields.at(5), 'abc12399');
    await tester.tap(find.text('Create account'));
    await tester.pump();
    expect(find.text('Passwords do not match'), findsOneWidget);
  });

  testWidgets('register requires a mobile number', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: RegisterScreen())));
    await tester.tap(find.text('Create account'));
    await tester.pump();
    expect(find.text('Mobile is required'), findsOneWidget);
  });

  testWidgets('change password checks the new password before calling the API', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: ChangePasswordScreen())));
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'abc12345');
    await tester.enterText(fields.at(1), 'abc12345');
    await tester.enterText(fields.at(2), 'xyz12345');
    await tester.tap(find.widgetWithText(FilledButton, 'Change password'));
    await tester.pump();
    expect(find.text('Must be different from the current password'), findsOneWidget);
    expect(find.text('Passwords do not match'), findsOneWidget);
    expect(find.text('Forgot current password?'), findsOneWidget);
  });
}
