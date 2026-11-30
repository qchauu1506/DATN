
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:frontend/app/careerly_app.dart';

void main() {
  testWidgets(
    'Careerly App khoi dong thanh cong',
    (WidgetTester tester) async {
      // Khởi chạy ứng dụng Careerly
      await tester.pumpWidget(
        const CareerlyApp(),
      );

      // Kiểm tra ứng dụng MaterialApp tồn tại
      expect(
        find.byType(MaterialApp),
        findsOneWidget,
      );
    },
  );
}
