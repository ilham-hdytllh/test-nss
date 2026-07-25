import 'package:flutter_test/flutter_test.dart';
import 'package:test/main.dart';

void main() {
  testWidgets('Vehicle inspection form initial render test', (WidgetTester tester) async {
    await tester.pumpWidget(const VehicleInspectionApp());
    expect(find.text('Form Inspeksi Kendaraan'), findsOneWidget);
  });
}
