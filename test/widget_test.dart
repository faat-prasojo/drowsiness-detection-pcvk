import 'package:ecr_monitor/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('layar utama tampil tanpa exception', (tester) async {
    await tester.pumpWidget(const EcrApp());
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('ECR'), findsOneWidget);
    expect(find.text('MONITOR'), findsOneWidget);
    // tanpa kamera di lingkungan uji, mesin tetap menampilkan nilai kosong
    expect(find.text('—'), findsWidgets);
  });
}
