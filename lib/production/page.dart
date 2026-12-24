import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/production/logic.dart';
import 'package:tts_studio/production/project_view.dart';
import 'package:tts_studio/production/review_view.dart';
import 'package:tts_studio/production/script_view.dart';
import 'package:tts_studio/production/start_view.dart';

/// Turns a script into finished dubbing: paste it, check how it is split,
/// then generate, listen to and redo its segments.
class ProductionPage extends ConsumerWidget {
  const ProductionPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dubbing = ref.watch(dubbingProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FrostPageHeader(title: FrostText(t.production.title)),
        Expanded(
          child: ListenableBuilder(
            listenable: dubbing,
            builder: (context, _) => switch (dubbing.view) {
              DubbingView.start => StartView(dubbing: dubbing),
              DubbingView.script => ScriptView(dubbing: dubbing),
              DubbingView.project => ProjectView(dubbing: dubbing),
              DubbingView.review => ReviewView(dubbing: dubbing),
            },
          ),
        ),
      ],
    );
  }
}
