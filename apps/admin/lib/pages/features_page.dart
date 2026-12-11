import 'package:flutter/material.dart';
import 'package:mishkat_shared/mishkat_shared.dart';

import '../state/admin_controller.dart';
import '../state/labels.dart';
import 'common.dart';

class FeaturesPage extends StatelessWidget {
  const FeaturesPage({super.key, required this.controller});
  final AdminController controller;

  @override
  Widget build(BuildContext context) {
    return AdminPage(
      controller: controller,
      title: 'الأقسام والميزات والأزرار',
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final d = controller.draft;
          if (d == null) return const SizedBox.shrink();
          final readOnly = !controller.can('config:write');
          return ListView(
            children: <Widget>[
              const SectionTitle('الأقسام'),
              for (final id in kRemoteSections)
                SwitchListTile(
                  key: ValueKey('section-$id'),
                  title: Text(labelOf(kSectionLabels, id)),
                  value: d.sectionEnabled(id),
                  onChanged: readOnly ? null : (v) => controller.edit((c) => c.withSection(id, v)),
                ),
              const SectionTitle('الميزات'),
              for (final id in kRemoteFeatures)
                SwitchListTile(
                  key: ValueKey('feature-$id'),
                  title: Text(labelOf(kFeatureLabels, id)),
                  value: d.featureEnabled(id),
                  onChanged: readOnly ? null : (v) => controller.edit((c) => c.withFeature(id, v)),
                ),
              const SectionTitle('الأزرار'),
              for (final id in kRemoteButtons)
                SwitchListTile(
                  key: ValueKey('button-$id'),
                  title: Text(id, textDirection: TextDirection.ltr, textAlign: TextAlign.start),
                  value: d.buttonVisible(id),
                  onChanged: readOnly ? null : (v) => controller.edit((c) => c.withButton(id, v)),
                ),
              const SizedBox(height: 24),
            ],
          );
        },
      ),
    );
  }
}
