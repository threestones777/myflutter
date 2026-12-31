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
final _digitRunPattern = RegExp(r'(?<![0-9a-zA-Z])\d{4,8}(?![0-9a-zA-Z])');
final _codeKeyword = RegExp(
  r'验证码|校验码|动态码|确认码|动态密码|动态口令|'
  r'\b(?:otp|(?:verification|login|security)\s+code|one[- ]time (?:code|password|passcode))\b',
  caseSensitive: false,
);
final _clauseBreak = RegExp(r'[，,。;；!?！？\d]');
final _codePrefix = RegExp(
  r'^[\s:：为是【】\[\]()（）-]*(?:is\s*:?\s*)?$',
  caseSensitive: false,
);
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

  for (final hit in _codeKeyword.allMatches(body)) {
    if (_overlaps(spans, hit.start, hit.end)) continue;
    final low = max(0, hit.start - 16);
    final high = min(body.length, hit.end + 16);
    _Span? best;
    var bestScore = 1 << 30;
    for (final run in _digitRunPattern.allMatches(body, low)) {
      if (run.start >= high) break;
      if (_overlaps(spans, run.start, run.end)) continue;
      final after = run.start >= hit.end;
      final gap = after
          ? body.substring(hit.end, run.start)
          : body.substring(run.end, hit.start);
      // 不跨分句猜测。尾号、订单号等可能比“验证码为：”后面的数字更近。
      if (_clauseBreak.hasMatch(gap)) continue;
      final score = after && _codePrefix.hasMatch(gap) ? -1 : gap.length;
      if (score < bestScore) {
        bestScore = score;
        best = _Span(run.start, run.end, SmsBodySegmentKind.code);
      }
    }
    if (best != null) spans.add(best);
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
