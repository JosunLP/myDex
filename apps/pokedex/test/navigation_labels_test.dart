import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mydex_app/app/shell.dart';
import 'package:mydex_app/app/theme.dart';
import 'package:mydex_app/l10n/generated/app_localizations.dart';

/// The bottom bar must never break a label inside a word ("Sammlun-g").
void main() {
  setUpAll(() async {
    final loader = FontLoader(AppFonts.sans);
    for (final weight in ['Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
      loader.addFont(
        Future.value(
          ByteData.sublistView(
            File('assets/fonts/PlusJakartaSans-$weight.ttf').readAsBytesSync(),
          ),
        ),
      );
    }
    await loader.load();
  });

  GoRouter router() => GoRouter(
    initialLocation: '/2',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => AppShell(shell: shell),
        branches: [
          for (var i = 0; i < 5; i++)
            StatefulShellBranch(
              routes: [
                GoRoute(path: '/$i', builder: (_, _) => const SizedBox()),
              ],
            ),
        ],
      ),
    ],
  );

  for (final locale in AppLocalizations.supportedLocales) {
    for (final (width, scale, bold) in const [
      (411.0, 1.0, false),
      (360.0, 1.0, false),
      (360.0, 1.3, true),
      (320.0, 2.0, true),
    ]) {
      testWidgets('$locale, $width px, ${scale}x, bold: $bold', (tester) async {
        tester.view.physicalSize = Size(width, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp.router(
            theme: buildTheme(Brightness.light),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            locale: locale,
            routerConfig: router(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale), boldText: bold),
              child: child!,
            ),
          ),
        );
        await tester.pumpAndSettle();
        final labels = find.descendant(
          of: find.byType(NavigationBar),
          matching: find.byType(RichText),
        );
        var checked = 0;
        for (final element in labels.evaluate()) {
          final paragraph = element.renderObject! as RenderParagraph;
          final text = paragraph.text.toPlainText();
          if (text.runes.length < 2) continue; // icons
          final boxes = paragraph.getBoxesForSelection(
            TextSelection(baseOffset: 0, extentOffset: text.length),
          );
          expect(
            boxes.map((b) => b.top.round()).toSet(),
            hasLength(1),
            reason: '"$text" wraps',
          );
          checked++;
        }
        expect(checked, 5);
      });
    }
  }
}
