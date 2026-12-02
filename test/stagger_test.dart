import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playhub_manager/widgets/common.dart';

double _opacityOf(WidgetTester t, String label) {
  final f = find.ancestor(
      of: find.text(label), matching: find.byType(FadeTransition));
  return t.widget<FadeTransition>(f.first).opacity.value;
}

void main() {
  testWidgets('stagger replays when items re-enter, scrolling down then up',
      (tester) async {
    final controller = ScrollController();
    await tester.pumpWidget(MaterialApp(
      home: SizedBox(
        height: 400,
        child: StaggeredList(children: [
          for (var i = 0; i < 30; i++)
            SizedBox(height: 100, child: Text('row $i')),
        ]),
      ),
    ));
    // نربط الـ controller عبر Scrollable الموجود
    final scrollable = tester.state<ScrollableState>(find.byType(Scrollable));
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(_opacityOf(tester, 'row 0'), 1.0);
    controller.dispose();

    // تمرير لأسفل: الصف 0 يخرج
    scrollable.position.jumpTo(1500);
    await tester.pump();
    await tester.pump();
    await tester.pumpAndSettle(const Duration(seconds: 2));
    // صف جديد ظهر بعد التمرير ويجب أن يكتمل ظهوره
    expect(find.text('row 0'), findsNothing);

    // تمرير لأعلى: الصف 0 يعود ويجب أن تبدأ حركته من الصفر
    scrollable.position.jumpTo(0);
    await tester.pump();
    final fresh = _opacityOf(tester, 'row 0');
    expect(fresh, lessThan(1.0), reason: 'animation must restart on return');
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(_opacityOf(tester, 'row 0'), 1.0);

    // الآن الصف 4 (غير مرئي لكنه مبني ضمن cache) يخرج ويعود دون إعادة بناء
    scrollable.position.jumpTo(250);
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(_opacityOf(tester, 'row 4'), 1.0);
    scrollable.position.jumpTo(0); // row 4 (offset 400) still in view of 400 height? no
    await tester.pumpAndSettle(const Duration(seconds: 2));
  });

  testWidgets('item that stays built but leaves viewport replays on return',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: SizedBox(
        height: 300,
        child: SingleChildScrollView(
          child: Column(children: [
            for (var i = 0; i < 10; i++)
              StaggeredItem(
                  index: i, child: SizedBox(height: 100, child: Text('it $i'))),
          ]),
        ),
      ),
    ));
    await tester.pumpAndSettle(const Duration(seconds: 2));
    final scrollable = tester.state<ScrollableState>(find.byType(Scrollable));
    scrollable.position.jumpTo(700); // it 0 مبني لكنه خارج الشاشة
    await tester.pump();
    await tester.pump();
    expect(_opacityOf(tester, 'it 0'), 0.0);
    scrollable.position.jumpTo(0);
    await tester.pump();
    await tester.pump();
    expect(_opacityOf(tester, 'it 0'), lessThan(1.0));
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(_opacityOf(tester, 'it 0'), 1.0);
  });
}
