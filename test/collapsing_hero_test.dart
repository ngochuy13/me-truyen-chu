import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metruyen_moi/pages/home/collapsing_hero.dart';

void main() {
  testWidgets('collapsing hero clips content without overflow when shrunk', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CustomScrollView(
            slivers: [
              SliverPersistentHeader(
                delegate: CollapsingHeroDelegate(
                  height: 200,
                  child: Column(
                    mainAxisSize: MainAxisSize.max,
                    children: [
                      const SizedBox(height: 176),
                      const SizedBox(height: 8),
                      Container(width: 18, height: 6, color: Colors.red),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 1200,
                  child: const ColoredBox(color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    // Cuộn xuống để header co còn nhỏ hơn nội dung cố định (~190px) — bản cũ
    // văng RenderFlex overflow tại đây.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -140));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
}
