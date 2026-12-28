import 'package:checks/checks.dart';
import 'package:conduit_core/models/note.dart';
import 'package:test/test.dart';

// Shapes as Open WebUI 0.14.3 returns them.
Map<String, dynamic> _page(String id, String md) => {
  'id': id,
  'content': {'md': md},
};

Map<String, dynamic> _data(List<Map<String, dynamic>> pages) => {
  'content': {'md': 'edited'},
  'versions': <dynamic>[],
  'pages': pages,
  'pages_revision': 1,
  'search_text': 'x',
  'inline_tags': <dynamic>[],
};

void main() {
  test('an update of a one-page note writes that page and nothing derived', () {
    final body = noteUpdateBody({
      'title': 't',
      'data': _data([_page('main', 'old')]),
    });

    check(body['page_id']).equals('main');
    check(body['data'] as Map).deepEquals({
      'content': {'md': 'edited'},
      'versions': <dynamic>[],
    });
  });

  test('an update of a two-page note never sends the joined content', () {
    final body = noteUpdateBody({
      'data': _data([_page('main', 'a'), _page('b', 'b')]),
    });

    check(body.containsKey('page_id')).isFalse();
    check(body['data'] as Map).deepEquals({'versions': <dynamic>[]});
  });

  test('a row without pages sends no null files and no page', () {
    final body = noteUpdateBody({
      'data': {
        'content': {'md': 'x'},
        'files': null,
      },
    });

    check(body).deepEquals({
      'data': {
        'content': {'md': 'x'},
      },
    });
  });

  test('a copy keeps several pages and rebuilds a single one', () {
    final two = [_page('main', 'a'), _page('b', 'b')];

    check(noteCreateData(_data(two))['pages']).equals(two);
    check(noteCreateData(_data([two.first])).containsKey('pages')).isFalse();
  });

  test('the model counts pages', () {
    final note = Note.fromJson({
      'id': 'n',
      'user_id': 'u',
      'title': 't',
      'data': _data([_page('main', 'a'), _page('b', 'b')]),
      'created_at': 1,
      'updated_at': 1,
    });

    check(note.data.pageCount).equals(2);
  });
}
