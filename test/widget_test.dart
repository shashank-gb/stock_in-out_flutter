import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_out/main.dart';
import 'package:in_out/services/offline_sync_service.dart';

void main() {
  testWidgets('StockInOutApp renders Counter tab smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: StockInOutApp()));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Counter'), findsWidgets);
    OfflineSyncEngine().dispose();
  });
}
