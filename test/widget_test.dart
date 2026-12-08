import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:daily_dairy/core/storage/offline_queue.dart';
import 'package:daily_dairy/core/utils/formatters.dart';
import 'package:daily_dairy/widgets/quantity_stepper.dart';
import 'package:daily_dairy/widgets/status_badge.dart';

void main() {
  test('AppFormatters formats Indian rupees cleanly', () {
    expect(AppFormatters.rupees(6000), '₹60');
    expect(AppFormatters.rupees(200000), '₹2,000');
    expect(AppFormatters.rupees(-4500), '-₹45');
    expect(AppFormatters.rupees(10000, showSign: true), '+₹100');
  });

  test('OfflineQueueStorage enqueues, deduplicates by deliveryId, and removes by key', () async {
    SharedPreferences.setMockInitialValues({});
    final storage = OfflineQueueStorage();

    await storage.enqueue(const OfflineDeliveryAction(
      idempotencyKey: 'k1',
      deliveryId: 'del_1',
      status: 'delivered',
      proofLat: 12.97,
      proofLng: 77.64,
      clientTimestampMs: 1700000000000,
    ));
    // Re-enqueuing same deliveryId replaces locally instead of duplicating
    await storage.enqueue(const OfflineDeliveryAction(
      idempotencyKey: 'k2',
      deliveryId: 'del_1',
      status: 'delivered',
      proofLat: 12.97,
      proofLng: 77.64,
      clientTimestampMs: 1700000005000,
    ));

    final pending = await storage.getPendingActions();
    expect(pending.length, 1);
    expect(pending.first.idempotencyKey, 'k2');

    await storage.removeByKeys({'k2'});
    expect((await storage.getPendingActions()).isEmpty, true);
  });

  testWidgets('QuantityStepper increments and decrements within bounds', (tester) async {
    int qty = 2;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => QuantityStepper(
              value: qty,
              min: 1,
              max: 5,
              onChanged: (v) => setState(() => qty = v),
            ),
          ),
        ),
      ),
    );

    expect(find.text('2'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.add));
    await tester.pump();
    expect(find.text('3'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.remove));
    await tester.pump();
    expect(find.text('2'), findsOneWidget);
  });

  testWidgets('StatusBadge renders semantic delivery labels', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              StatusBadge.fromDeliveryStatus('delivered'),
              StatusBadge.fromDeliveryStatus('not_delivered'),
              StatusBadge.fromDeliveryStatus('skipped'),
            ],
          ),
        ),
      ),
    );

    expect(find.text('Delivered'), findsOneWidget);
    expect(find.text('Not Delivered'), findsOneWidget);
    expect(find.text('Skipped'), findsOneWidget);
  });
}
