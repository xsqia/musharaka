import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:musharaka/core/network/api_exception.dart';
import 'package:musharaka/features/auth/data/auth_repository.dart';
import 'package:musharaka/features/auth/presentation/login_screen.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

void main() {
  late MockAuthRepository repository;

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [authRepositoryProvider.overrideWithValue(repository)],
      child: const MaterialApp(home: Directionality(textDirection: TextDirection.rtl, child: LoginScreen())),
    ));
    await tester.pump();
  }

  setUp(() {
    repository = MockAuthRepository();
    when(() => repository.restoreSession()).thenAnswer((_) async => null);
  });

  testWidgets('validates the form before calling the API', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pump();
    expect(find.text('البريد الإلكتروني مطلوب'), findsOneWidget);
    verifyNever(() => repository.login(any(), any()));
  });

  testWidgets('shows the server error on failed login', (tester) async {
    when(() => repository.login(any(), any())).thenThrow(ApiException('البريد الإلكتروني أو كلمة المرور غير صحيحة.'));
    await pump(tester);
    await tester.enterText(find.byKey(const Key('login-email')), 'user@musharaka.test');
    await tester.enterText(find.byKey(const Key('login-password')), 'wrong-pass');
    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('login-error')), findsOneWidget);
    verify(() => repository.login('user@musharaka.test', 'wrong-pass')).called(1);
  });
}
