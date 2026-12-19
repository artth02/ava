import 'dart:ui' show ImageFilter;

import 'package:ava/l10n/app_localizations.dart';
import 'package:ava/presentation/theme/ava_theme.dart';
import 'package:ava/presentation/widgets/sectioned_dialog.dart';
import 'package:ava/presentation/widgets/tabbed_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(Widget home) => MaterialApp(
      theme: AvaTheme.build(),
      localizationsDelegates: AppL10n.localizationsDelegates,
      supportedLocales: AppL10n.supportedLocales,
      home: home,
    );

List<DialogSection> _sections() => [
      DialogSection(
          icon: Icons.mic,
          label: 'First',
          builder: (_) => const Text('first body')),
      DialogSection(
          icon: Icons.tune,
          label: 'Second',
          builder: (_) => const Text('second body')),
    ];

void main() {
  group('buildTabbedPanelPath', () {
    // Panel left edge at x=220; the tab spans y 64..108 and reaches out to x=12.
    final path = buildTabbedPanelPath(
      panel: const Rect.fromLTRB(220, 12, 1200, 700),
      tabTop: 64,
      tabHeight: 44,
      tabLeft: 12,
    );

    test('covers the panel and the tab', () {
      expect(path.contains(const Offset(600, 300)), isTrue); // panel body
      expect(path.contains(const Offset(100, 86)), isTrue); // inside the tab
    });

    test('leaves the rail above and below the tab empty', () {
      expect(path.contains(const Offset(100, 40)), isFalse);
      expect(path.contains(const Offset(100, 200)), isFalse);
    });

    test('curves concavely where the tab meets the panel', () {
      // Inside the fillet circle just under the tab: a notch, not material.
      expect(path.contains(const Offset(215, 118)), isFalse);
      // Right at the corner it is still filled.
      expect(path.contains(const Offset(219, 110)), isTrue);
    });

    test('rounds the outer corners of the tab', () {
      expect(path.contains(const Offset(13, 65)), isFalse); // corner cut off
      expect(path.contains(const Offset(30, 66)), isTrue);
    });

    test('rejects a tab too close to the panel corner', () {
      expect(
        () => buildTabbedPanelPath(
          panel: const Rect.fromLTRB(220, 12, 1200, 700),
          tabTop: 20,
          tabHeight: 44,
          tabLeft: 12,
        ),
        throwsAssertionError,
      );
    });
  });

  group('SectionedDialog', () {
    double tabTop(WidgetTester tester) => tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((p) => p.painter)
        .whereType<TabbedPanelPainter>()
        .single
        .tabTop;

    testWidgets('switching sections swaps the pane and slides the tab',
        (tester) async {
      await tester.pumpWidget(_app(
        Scaffold(body: SectionedDialog(title: 'Title', sections: _sections())),
      ));
      expect(find.text('first body'), findsOneWidget);
      final before = tabTop(tester);

      await tester.tap(find.text('Second'));
      await tester.pumpAndSettle();

      expect(find.text('second body'), findsOneWidget);
      expect(find.text('first body'), findsNothing);
      expect(tabTop(tester) - before, 48); // one row (44) + gap (4)
    });

    testWidgets('the panel has no heading of its own and closes the dialog',
        (tester) async {
      await tester.pumpWidget(_app(
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) =>
                    SectionedDialog(title: 'Title', sections: _sections()),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('Title'), findsOneWidget);
      expect(find.text('First'), findsOneWidget); // the rail row only

      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      expect(find.byType(SectionedDialog), findsNothing);
    });

    Future<void> openOverApp(WidgetTester tester, DialogSection section) async {
      await tester.pumpWidget(_app(
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showSectionedDialog(
                context,
                builder: (_) =>
                    SectionedDialog(title: 'Title', sections: [section]),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    testWidgets('the app behind blurs, and a click outside closes it',
        (tester) async {
      await openOverApp(tester, _sections().first);
      final blur = tester.widget<BackdropFilter>(find
          .ancestor(
              of: find.byType(SectionedDialog),
              matching: find.byType(BackdropFilter))
          .first);
      expect(blur.enabled, isTrue);
      expect(
          blur.filter,
          ImageFilter.blur(
              sigmaX: kDialogBackdropSigma, sigmaY: kDialogBackdropSigma));

      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.byType(SectionedDialog), findsNothing);
      expect(find.byType(BackdropFilter), findsNothing);
    });

    testWidgets('a list starts clear of the close button and scrolls under it',
        (tester) async {
      await openOverApp(
        tester,
        DialogSection(
          icon: Icons.mic,
          label: 'First',
          builder: (context) => ListView(
            padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
            children: [
              for (var i = 0; i < 30; i++)
                SizedBox(height: 60, child: Text('row $i')),
            ],
          ),
        ),
      );
      final close = tester.getRect(find.byType(IconButton));
      expect(tester.getTopLeft(find.text('row 0')).dy,
          greaterThanOrEqualTo(close.bottom));
      // The list itself reaches the panel's top edge.
      expect(tester.getTopLeft(find.byType(ListView)).dy, lessThan(close.top));
    });
  });
}
