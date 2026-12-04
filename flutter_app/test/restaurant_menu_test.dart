import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_canteen/customer_complete.dart';

void main() {
  testWidgets('menu add control turns green and tracks item quantity', (
    tester,
  ) async {
    CustomerState.clear();
    addTearDown(CustomerState.clear);

    await tester.pumpWidget(
      MaterialApp(
        home: RestaurantPage({
          'id': 'restaurant-1',
          'name': 'Test Kitchen',
          'image': '',
          'cuisine': ['Indian'],
          'menu': [
            {
              'id': 'dish-1',
              'name': 'Paneer Bowl',
              'category': 'Mains',
              'price': 180,
              'veg': true,
              'image': '',
            },
          ],
        }),
      ),
    );

    expect(find.text('ADD'), findsOneWidget);
    await tester.tap(find.text('ADD'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));

    expect(find.text('ADDED 1'), findsOneWidget);
    final addedControl = tester.widget<Container>(
      find.byKey(const ValueKey('quantity')),
    );
    expect(
      (addedControl.decoration! as BoxDecoration).color,
      const Color(0xFF1BA672),
    );

    await tester.ensureVisible(find.byTooltip('Add one more'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Add one more'));
    await tester.pump();
    expect(find.text('ADDED 2'), findsOneWidget);

    await tester.ensureVisible(find.byTooltip('Remove one'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Remove one'));
    await tester.pump();
    expect(find.text('ADDED 1'), findsOneWidget);

    await tester.ensureVisible(find.textContaining('View cart'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('View cart'));
    await tester.pumpAndSettle();
    expect(find.text('Your cart'), findsOneWidget);
    expect(find.textContaining('Continue to checkout'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Order history'));
    await tester.pumpAndSettle();
    expect(find.text('Order history'), findsOneWidget);
    expect(find.text('Your order history lives here'), findsOneWidget);
  });
}
