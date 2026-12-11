import 'package:flutter/material.dart';

import '../state/admin_controller.dart';
import 'common.dart';

class AuditPage extends StatefulWidget {
  const AuditPage({super.key, required this.controller});
  final AdminController controller;

  @override
  State<AuditPage> createState() => _AuditPageState();
}

class _AuditPageState extends State<AuditPage> {
  @override
  void initState() {
    super.initState();
    // Not during build: the controller notifies synchronously when it starts loading.
    WidgetsBinding.instance.addPostFrameCallback((_) => widget.controller.loadAudit());
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return AdminPage(
      controller: c,
      title: 'سجل العمليات',
      withSaveBar: false,
      child: ListenableBuilder(
        listenable: c,
        builder: (context, _) => ListView(
          children: <Widget>[
            for (final e in c.audit)
              ListTile(
                title: Text(e.action, textDirection: TextDirection.ltr, textAlign: TextAlign.start),
                subtitle: Text('${e.adminUsername ?? '-'} • ${e.at}'),
              ),
          ],
        ),
      ),
    );
  }
}
