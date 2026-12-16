import 'dart:math';

enum SmsBodySegmentKind { text, link, code }

class SmsBodySegment {
  const SmsBodySegment(this.kind, this.text);

  final SmsBodySegmentKind kind;
  final String text;
}

final _linkPattern = RegExp(
  r'https?://[^\s\u4e00-\u9fff\uff00-\uffef]+',
  caseSensitive: false,
);
final _digitRunPattern = RegExp(r'(?<!\d)\d{4,8}(?!\d)');
const _codeKeywords = ['验证码', '校验码', '动态码', '确认码', '动态密码'];
const _trailingPunctuation = '.,;:!?)]}>\'"';

List<SmsBodySegment> parseSmsBody(String body) {
  if (body.isEmpty) return const [];
  final spans = <_Span>[];

  for (final match in _linkPattern.allMatches(body)) {
    var end = match.end;
    while (end > match.start && _trailingPunctuation.contains(body[end - 1])) {
      end--;
    }
    if (end - match.start > 'https://'.length) {
      spans.add(_Span(match.start, end, SmsBodySegmentKind.link));
    }
  }

  for (final keyword in _codeKeywords) {
    for (final hit in RegExp(RegExp.escape(keyword)).allMatches(body)) {
      final low = max(0, hit.start - 16);
      final high = min(body.length, hit.end + 16);
      _Span? best;
      var bestGap = 1 << 30;
      for (final run in _digitRunPattern.allMatches(body, low)) {
        if (run.start >= high) break;
        if (_overlaps(spans, run.start, run.end)) continue;
        final gap = run.end <= hit.start
            ? hit.start - run.end
            : (run.start >= hit.end ? run.start - hit.end : 0);
        if (gap < bestGap) {
          bestGap = gap;
          best = _Span(run.start, run.end, SmsBodySegmentKind.code);
        }
      }
      if (best != null) spans.add(best);
    }
  }

  if (spans.isEmpty) return [SmsBodySegment(SmsBodySegmentKind.text, body)];

  spans.sort((a, b) => a.start.compareTo(b.start));
  final segments = <SmsBodySegment>[];
  var cursor = 0;
  for (final span in spans) {
    if (span.start < cursor) continue;
    if (span.start > cursor) {
      segments.add(
        SmsBodySegment(
          SmsBodySegmentKind.text,
          body.substring(cursor, span.start),
        ),
      );
    }
    segments.add(
      SmsBodySegment(span.kind, body.substring(span.start, span.end)),
    );
    cursor = span.end;
  }
  if (cursor < body.length) {
    segments.add(
      SmsBodySegment(SmsBodySegmentKind.text, body.substring(cursor)),
    );
  }
  return segments;
}

bool _overlaps(List<_Span> spans, int start, int end) =>
    spans.any((span) => start < span.end && span.start < end);

class _Span {
  _Span(this.start, this.end, this.kind);

  final int start;
  final int end;
  final SmsBodySegmentKind kind;
}
