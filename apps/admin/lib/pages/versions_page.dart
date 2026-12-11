import 'package:flutter/material.dart';

import '../state/admin_controller.dart';
import 'common.dart';

class VersionsPage extends StatefulWidget {
  const VersionsPage({super.key, required this.controller});
  final AdminController controller;

  @override
  State<VersionsPage> createState() => _VersionsPageState();
}

class _VersionsPageState extends State<VersionsPage> {
  @override
  void initState() {
    super.initState();
    // Not during build: the controller notifies synchronously when it starts loading.
    WidgetsBinding.instance.addPostFrameCallback((_) => widget.controller.loadVersions());
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return AdminPage(
      controller: c,
      title: 'النسخ والاسترجاع',
      withSaveBar: false,
      child: ListenableBuilder(
        listenable: c,
        builder: (context, _) {
          final current = c.server?.version;
          return ListView(
            children: <Widget>[
              for (final v in c.versions)
                ListTile(
                  key: ValueKey('version-${v.version}'),
                  title: Text('النسخة ${v.version}${v.version == current ? ' (المنشورة الآن)' : ''}'),
                  subtitle: Text(<String>[
                    if (v.createdByUsername != null) v.createdByUsername!,
                    v.createdAt,
                    if (v.rolledBackFrom != null) 'استرجاع من ${v.rolledBackFrom}',
                    if (v.note.isNotEmpty) v.note,
                  ].join(' • ')),
                  trailing: v.version == current || !c.can('config:write')
                      ? null
                      : TextButton(
                          key: ValueKey('rollback-${v.version}'),
                          onPressed: c.busy
                              ? null
                              : () async {
                                  if (await confirm(context, 'استرجاع إعدادات النسخة ${v.version} ونشرها الآن؟ (تُحفظ كنسخة جديدة ولا يُحذف السجل)', action: 'استرجاع')) {
                                    await c.rollback(v.version);
                                  }
                                },
                          child: const Text('استرجاع'),
                        ),
                ),
            ],
          );
        },
      ),
    );
  }
}
