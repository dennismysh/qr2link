import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr2link/models/decoded_qr.dart';
import 'package:qr2link/widgets/result_card.dart';

void main() {
  Future<void> show(WidgetTester tester, String raw) => tester.pumpWidget(
    MaterialApp(
      home: Scaffold(body: ResultCard(result: DecodedQr(raw))),
    ),
  );

  testWidgets('offers Open for web links', (tester) async {
    await show(tester, 'https://example.com');
    expect(find.text('Link detected'), findsOneWidget);
    expect(find.text('Open'), findsOneWidget);
  });

  for (final raw in ['plain text', 'javascript:alert(1)', 'WIFI:S:Home;;']) {
    testWidgets('does not offer Open for $raw', (tester) async {
      await show(tester, raw);
      expect(find.text('Text detected'), findsOneWidget);
      expect(find.text('Open'), findsNothing);
    });
  }

  testWidgets('Copy puts the text on the clipboard', (tester) async {
    Object? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'];
        }
        return null;
      },
    );
    await show(tester, 'https://example.com');
    await tester.tap(find.text('Copy'));
    await tester.pump();
    expect(copied, 'https://example.com');
    expect(find.text('Copied to clipboard'), findsOneWidget);
  });
}
