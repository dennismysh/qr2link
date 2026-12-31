import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr2link/widgets/drop_zone.dart';

void main() {
  late int clipboardReads;
  late List<String> errors;

  Future<void> open(WidgetTester tester) async {
    clipboardReads = 0;
    errors = [];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DropZone(
            onBytes: (_) {},
            onError: errors.add,
            readClipboard: () async {
              clipboardReads++;
              return null;
            },
            child: const SizedBox.shrink(),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  for (final (name, modifier) in [
    ('Ctrl', LogicalKeyboardKey.controlLeft),
    ('Cmd', LogicalKeyboardKey.metaLeft),
  ]) {
    testWidgets('$name+V pastes right after the page opens', (tester) async {
      await open(tester);
      await tester.sendKeyDownEvent(modifier);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
      await tester.sendKeyUpEvent(modifier);
      await tester.pump();
      expect(clipboardReads, 1);
    });
  }

  testWidgets('the paste button pastes, and says if it cannot', (tester) async {
    await open(tester);
    await tester.tap(find.text('Paste from clipboard'));
    await tester.pump();
    expect(clipboardReads, 1);
    expect(errors, ['Clipboard is not available on this platform.']);
  });
}
