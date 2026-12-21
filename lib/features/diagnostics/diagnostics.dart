import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../tracking/session.dart';
import '../strings.dart';

Future<void> diagnostics(BuildContext context, Session s) async {
  if (!internal) return;
  final t = context.words;
  await showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (ctx) => FractionallySizedBox(
      heightFactor: .82,
      child: SafeArea(
        child: ListenableBuilder(
          listenable: s,
          builder: (_, child) {
            final v = s.access.values;
            final data = [
              for (final key in [
                'permission',
                'running',
                'validating',
                'supported',
                'registration',
                'automatic',
                'stationRegistered',
                'background',
                'motion',
                'notifications',
                'sound',
                'banners',
                'lockScreen',
                'failure',
                'backgroundRefresh',
                'health',
                'wake',
                'wakeMs',
                'wakeToFixMs',
                'latencyMs',
                'listenerAtFirstFix',
              ])
                if (v[key] != null) '$key = ${v[key]}',
              ...s.log,
            ];
            return Column(
              children: [
                ListTile(
                  title: Text(t('Diagnostika', 'Diagnostics')),
                  trailing: IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ),
                Wrap(
                  children: [
                    TextButton(
                      onPressed: s.clear,
                      child: Text(t('Izbriši dnevnik', 'Clear log')),
                    ),
                    TextButton(
                      onPressed: () async {
                        await Clipboard.setData(
                          ClipboardData(text: data.join('\n')),
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                      child: Text(
                        t('Kopiraj brez koordinat', 'Copy without coordinates'),
                      ),
                    ),
                  ],
                ),
                if (s.running && s.alerts && s.access.notifications)
                  TextButton(
                    onPressed: s.busy
                        ? null
                        : () async {
                            await s.armProbe();
                            if (ctx.mounted) Navigator.pop(ctx);
                          },
                    child: Text(
                      s.armed
                          ? t('Prekliči preizkus', 'Cancel test')
                          : t(
                              'DEMO · Preizkusi opozorilo v ozadju (60 s)',
                              'DEMO · Test background warning (60 s)',
                            ),
                    ),
                  ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    itemCount: data.length,
                    itemBuilder: (_, i) => Text(
                      data[i],
                      style: const TextStyle(
                        fontSize: 13,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    ),
  );
}
