import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mishkat_admin/admin_app.dart';

void main() {
  testWidgets('admin app starts, is Arabic RTL and shows the planned sections', (tester) async {
    await tester.pumpWidget(const MishkatAdminApp());
    await tester.pumpAndSettle();
    expect(find.text('لوحة تحكم مِشكاة'), findsWidgets);
    expect(find.text('ما ستديره هذه اللوحة'), findsOneWidget);
    final ctx = tester.element(find.byType(Scaffold).first);
    expect(Directionality.of(ctx), TextDirection.rtl);
  });

  testWidgets('admin shows no actionable buttons before the server exists', (tester) async {
    await tester.pumpWidget(const MishkatAdminApp());
    await tester.pumpAndSettle();
    expect(find.byType(ElevatedButton), findsNothing);
    expect(find.byType(FilledButton), findsNothing);
    expect(find.byType(TextButton), findsNothing);
  });
}
