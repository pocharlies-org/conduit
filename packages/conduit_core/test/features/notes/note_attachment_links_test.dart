import 'package:checks/checks.dart';
import 'package:conduit_core/features/notes/utils/note_attachment_links.dart';
import 'package:conduit_core/features/notes/utils/note_document_codec.dart';
import 'package:test/test.dart';

void main() {
  const link = '[a.pdf](/api/v1/files/f-1/content)';

  test('a link removed from inside a sentence leaves the sentence', () {
    check(removeNoteFileLink('see $link now', 'f-1')).equals('see  now\n');
  });

  test('a link on its own line goes with its blank line', () {
    check(removeNoteFileLink('one\n\n$link\n\ntwo', 'f-1'))
        .equals('one\n\ntwo\n');
    check(removeNoteFileLink('$link\n', 'f-1')).isEmpty();
  });

  test('a file name with markdown markers stays one link', () {
    for (final name in ['informe_QA_final.pdf', 'a*b*c.pdf', 'a__b__ ~~c~~']) {
      final stored = '**bold** [$name](/api/v1/files/f-1/content)\n';

      final document = documentFromMarkdown(stored);

      final linked = document.toDelta().toList().where(
        (op) => op.attributes?.containsKey('a') ?? false,
      );
      check(linked.map((op) => op.data)).deepEquals([name]);
      check(markdownFromDocument(document).trimRight()).equals(stored.trimRight());
    }
  });

  test('the editor keeps the links and images of an existing note', () {
    const stored =
        'Text ![map](/api/v1/files/img-1/content) more\n\n'
        '![photo](data:image/png;base64,AAAA)\n\n$link\n';

    final saved = markdownFromDocument(documentFromMarkdown(stored));

    check(saved).contains('![map](/api/v1/files/img-1/content)');
    check(saved).contains('![photo](data:image/png;base64,AAAA)');
    check(noteLinkedFiles(saved).map((f) => f['id'])).deepEquals(['f-1']);
  });
}
