// Scans every file that builds widgets: a gap, padding, radius, size, stroke,
// shadow, font size or animation length is a design token from
// `lib/theme/tokens.dart` (`Space`, `Radii`, `Sizes`, `Strokes`, `Depth`,
// `Display`, `TextSize`, `Motion`; colours from `Sky`).
//
// Copied from flutter_app_template's guard, which reads its tokens from the
// theme with `context.spacing` and so on; this app keeps its tokens as
// constants in one file, so the scan allows that file.
//
// A number written in a widget is invisible to the theme: it cannot follow a
// redesign, a denser desktop layout or a test that swaps the scale, and the
// same "16" ends up meaning five different things. This scan makes the
// literal a failing test instead of a review comment.
//
// What is flagged, in files that import a Flutter UI library:
// - any number other than 0 inside the arguments of a design constructor
//   (`EdgeInsets*`, `BorderRadius*`, `Radius.*`, `BoxConstraints*`,
//   `SizedBox*`, `Size*`, `Offset`, `Duration`, `TextStyle`, `BoxShadow`,
//   `Divider`, `VerticalDivider`), and
// - any number other than 0 passed to a design parameter (`width:`,
//   `size:`, `spacing:`, `fontSize:`, `opacity:`, `milliseconds:`, ...).
// A number next to an arithmetic operator is not flagged: it scales or
// complements a token (`spacing.md * 2`, `1 - progress`).
//
// Self-contained on purpose (only dart:io and flutter_test).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Files that may write design values, and why. Keyed by path suffix.
const _allowed = <String, String>{
  // The token definitions themselves.
  'lib/theme/': 'the design tokens and the ThemeData are defined here',
};

/// Constructors whose numeric arguments are design values.
final _designCall = RegExp(
  r'\b(?:EdgeInsets|EdgeInsetsDirectional|BorderRadius|'
  'BorderRadiusDirectional|Radius|BoxConstraints|SizedBox|Size|Offset|'
  'Duration|TextStyle|BoxShadow|Divider|VerticalDivider)'
  r'(?:\.\w+)?\s*$',
);

/// Parameter and field names whose numeric values are design values.
final _designNames = RegExp(
  'width|height|size|iconSize|fontSize|letterSpacing|wordSpacing|'
  'elevation|scrolledUnderElevation|spacing|runSpacing|radius|thickness|'
  'indent|endIndent|strokeWidth|blurRadius|spreadRadius|minHeight|'
  'maxHeight|minWidth|maxWidth|dimension|diameter|itemExtent|'
  'toolbarHeight|alpha|opacity|days|hours|minutes|seconds|milliseconds|'
  'microseconds',
);

final _opacityName = RegExp('alpha|opacity');

/// `name:` of a design parameter, possibly followed by a condition
/// (`alpha: hovered ? 0.1 : 0`), with the name in group 1.
final _designParam = RegExp(
  '\\b(${_designNames.pattern})\\s*:(?:[^,;(){}\\[\\]]*[?:])?\\s*\$',
);

final _uiImport = RegExp(
  r'''^import\s+['"]package:(?:flutter/(?:widgets|material|cupertino|'''
  '''painting|animation|rendering)|material_ui|cupertino_ui|'''
  '''cupertino_native_better)[/.]''',
  multiLine: true,
);

/// [source] with comments and string contents replaced by spaces, so line
/// and column numbers still match the file.
String _codeOnly(String source) {
  final out = StringBuffer();
  var i = 0;
  while (i < source.length) {
    final c = source[i];
    final next = i + 1 < source.length ? source[i + 1] : '';
    if (c == '/' && next == '/') {
      while (i < source.length && source[i] != '\n') {
        out.write(' ');
        i++;
      }
    } else if (c == '/' && next == '*') {
      while (i < source.length &&
          !(source[i] == '*' &&
              i + 1 < source.length &&
              source[i + 1] == '/')) {
        out.write(source[i] == '\n' ? '\n' : ' ');
        i++;
      }
      out.write('  ');
      i += 2;
    } else if (c == "'" || c == '"') {
      final triple = source.startsWith(c * 3, i);
      final quote = triple ? c * 3 : c;
      final raw = i > 0 && source[i - 1] == 'r';
      out.write(quote);
      i += quote.length;
      while (i < source.length && !source.startsWith(quote, i)) {
        if (!raw && source[i] == r'\') {
          out.write('  ');
          i += 2;
          continue;
        }
        out.write(source[i] == '\n' ? '\n' : ' ');
        i++;
      }
      out.write(quote);
      i += quote.length;
    } else {
      out.write(c);
      i++;
    }
  }
  return out.toString();
}

/// A line that holds a number on purpose says why, on that line or the one
/// above: `// not-a-token: a fraction of the screen, not a size`.
final _marker = RegExp(r'//\s*not-a-token:\s*\S.{8,}');

final _number = RegExp(r'(?<![\w.$])\d+(?:\.\d+)?(?:e-?\d+)?(?![\w.])');

/// `name =` or `double name =` (a constant, a field, a default value), with
/// the name in group 2 and the type in group 1.
final _assignment = RegExp(
  r'\b(?:(double|num)\s+)?(?:this\.)?(\w+)\s*(?<![=!<>])=\s*-?\s*$',
);

/// Every hard-coded design value in [source], as `line: text`.
List<String> _hardCoded(String source) {
  final code = _codeOnly(source);
  final raw = source.split('\n');
  int lineOf(int offset) => '\n'.allMatches(code.substring(0, offset)).length;
  String around(int from, int to) =>
      code.substring(from < 0 ? 0 : from, to > code.length ? code.length : to);

  // The text before each open parenthesis, innermost last.
  final calls = <String>[];
  final found = <String>[];
  for (final m in RegExp('[()]|${_number.pattern}').allMatches(code)) {
    final token = m[0]!;
    if (token == '(') {
      calls.add(around(m.start - 80, m.start));
      continue;
    }
    if (token == ')') {
      if (calls.isNotEmpty) calls.removeLast();
      continue;
    }
    final value = num.parse(token);
    if (value == 0) continue;
    final left = around(m.start - 80, m.start);
    final right = around(m.end, m.end + 80);
    // Scales or complements a token: `spacing.md * 2`, `1 - progress`.
    final arithmetic =
        RegExp(r'[-+*/%~]\s*$').hasMatch(left) &&
            !RegExp(r'[:,(?=]\s*-\s*$').hasMatch(left) ||
        RegExp(r'^\s*[-+*/%~]').hasMatch(right);
    if (arithmetic) continue;
    final unsigned = left.replaceFirst(RegExp(r'-\s*$'), '');

    final inDesignCall = calls.isNotEmpty && _designCall.hasMatch(calls.last);
    final param = _designParam.firstMatch(unsigned);
    // Fully opaque is not a design choice.
    final isDesignParam =
        param != null && !(value == 1 && param[1]!.contains(_opacityName));
    final assigned = _assignment.firstMatch(unsigned);
    // A declared constant or field that is a double (by type or by its
    // literal), or anything named like a size: `this.radius = 8`.
    final declared = RegExp(
      r'\b(?:const|final|var)\s+(?:(?:double|num)\s+)?\w+\s*=\s*-?\s*$',
    ).hasMatch(unsigned);
    final isDesignConstant =
        assigned != null &&
        (declared && (assigned[1] != null || token.contains('.')) ||
            RegExp(
              '^(?:${_designNames.pattern})\$',
              caseSensitive: false,
            ).hasMatch(assigned[2]!) ||
            assigned[2]!.contains(
              RegExp('Width|Height|Size|Radius|Spacing|Gap|Padding|Margin'),
            ));
    if (!inDesignCall && !isDesignParam && !isDesignConstant) continue;

    final line = lineOf(m.start);
    final justified =
        _marker.hasMatch(raw[line]) ||
        line > 0 && _marker.hasMatch(raw[line - 1].trimLeft());
    if (!justified) found.add('${line + 1}: ${raw[line].trim()}');
  }
  return found;
}

List<File> _uiSources() => [
  for (final root in [
    'lib',
    if (Directory('packages').existsSync())
      ...Directory('packages').listSync().map((d) => '${d.path}/lib'),
  ])
    if (Directory(root).existsSync())
      for (final f in Directory(root).listSync(recursive: true))
        if (f is File &&
            f.path.endsWith('.dart') &&
            !RegExp(r'\.(g|freezed|config|module)\.dart$').hasMatch(f.path) &&
            !f.path.contains('/l10n/gen/') &&
            !f.path.contains('/build/') &&
            !f.path.contains('/.dart_tool/') &&
            _uiImport.hasMatch(f.readAsStringSync()))
          f,
];

void main() {
  final files = _uiSources();

  test('the scan finds the widget code (guards against a vacuous pass)', () {
    expect(files.length, greaterThan(20));
  });

  test('the scanner flags what it should, and nothing else', () {
    expect(_hardCoded('EdgeInsets.all(16)'), hasLength(1));
    expect(_hardCoded('EdgeInsets.symmetric(\n  horizontal: 8,\n)'), [
      '2: horizontal: 8,',
    ]);
    expect(_hardCoded('BorderRadius.all(Radius.circular(26))'), [
      '1: BorderRadius.all(Radius.circular(26))',
    ]);
    expect(_hardCoded('Icon(icon, size: 18)'), hasLength(1));
    expect(_hardCoded('Duration(milliseconds: 420)'), hasLength(1));
    expect(_hardCoded('Offset(-2, 4)'), hasLength(2));
    expect(_hardCoded('Divider(height: 0.5)'), hasLength(1));
    expect(_hardCoded('x.withValues(alpha: 0.5)'), hasLength(1));
    expect(_hardCoded('SizedBox(height: spacing.md)'), isEmpty);
    expect(_hardCoded('EdgeInsets.all(spacing.md * 2)'), isEmpty);
    expect(_hardCoded('Opacity(opacity: 1 - t)'), isEmpty);
    expect(_hardCoded('EdgeInsets.only(bottom: max(0, a))'), isEmpty);
    expect(_hardCoded('Text(maxLines: 2)'), isEmpty);
    expect(_hardCoded('Flexible(flex: 2, child: c)'), isEmpty);
    expect(_hardCoded("Text('16 px') // EdgeInsets.all(16)"), isEmpty);
    expect(_hardCoded('list.take(3)'), isEmpty);
    expect(_hardCoded('x.withValues(alpha: on ? 0.1 : 0)'), [
      '1: x.withValues(alpha: on ? 0.1 : 0)',
    ]);
    expect(_hardCoded('Opacity(opacity: on ? 1 : 0)'), isEmpty);
    expect(_hardCoded('static const double _height = 48;'), [
      '1: static const double _height = 48;',
    ]);
    expect(_hardCoded('const new({this.radius = 8})'), hasLength(1));
    expect(_hardCoded('static const _gap = 12.0;'), hasLength(1));
    expect(_hardCoded('static const int maxItems = 20;'), isEmpty);
    expect(
      _hardCoded(
        '// not-a-token: a fraction of the screen, not a size\n'
        'static const double _half = 0.5;',
      ),
      isEmpty,
    );
    expect(
      _hardCoded('static const double _half = 0.5; // not-a-token: ok'),
      hasLength(1),
      reason: 'a marker needs a reason',
    );
  });

  test('widgets read every size, gap, radius and duration from the theme', () {
    final offenders = [
      for (final f in files)
        if (!_allowed.keys.any(f.path.contains))
          for (final hit in _hardCoded(f.readAsStringSync())) '${f.path}:$hit',
    ];
    expect(
      offenders,
      isEmpty,
      reason:
          'Read the value from the theme: context.spacing (gaps and '
          'padding), context.radii, context.sizes (icons, rows, handles), '
          'context.strokes (hairlines), context.opacities, context.motion '
          '(durations), context.textTheme (fonts). If no token fits, add one '
          'to packages/app_theme and give it a name that says what it is '
          'for.\n${offenders.join('\n')}',
    );
  });
}
