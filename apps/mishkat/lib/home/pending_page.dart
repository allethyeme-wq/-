import 'package:flutter/material.dart';

/// Shown for a section the dashboard enabled before its content was approved.
/// No religious text is displayed until its source and rights are verified.
class PendingContentPage extends StatelessWidget {
  const PendingContentPage({super.key, required this.title});
  final String title;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'المحتوى قيد المراجعة والتوثيق ولن يظهر قبل التحقق من مصدره وحقوقه.',
              key: ValueKey('pending-content'),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
}
