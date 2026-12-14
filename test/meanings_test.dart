import 'package:deepspeak/services/meanings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final m = Meanings({
    Meanings.key('Hello, how are you?'): 'Xin chào, bạn khỏe không?',
    Meanings.key("I'm fine."): 'Tôi khỏe.',
  });

  test('key ignores case, marks and curly quotes', () {
    expect(Meanings.key('  I’m FINE!! '), "i'm fine");
  });

  test('finds a sentence however it is written', () {
    expect(m.of('hello how are you'), 'Xin chào, bạn khỏe không?');
    expect(m.of('I’m fine.'), 'Tôi khỏe.');
  });

  test('joins the meanings of several sentences', () {
    expect(
      m.of("Hello, how are you? I'm fine."),
      'Xin chào, bạn khỏe không? Tôi khỏe.',
    );
  });

  test('no meaning when a part has none', () {
    expect(m.of("Hello, how are you? Who knows."), isNull);
    expect(m.of('...'), isNull);
  });
}
