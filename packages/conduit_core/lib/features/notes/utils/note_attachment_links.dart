/// A note's attachments as Open WebUI 0.14 stores them: links to the server
/// file inside the note's markdown. The server refuses a `data.files` update.
library;

/// `[name](/api/v1/files/{id}/content)`, not the `![...]` of an inline image.
RegExp _fileLink([String id = r'[\w-]+']) => RegExp(
  '(?<!!)\\[((?:\\\\.|[^\\[\\]\\\\])*)\\]\\(/api/v1/files/($id)/content\\)',
);

/// [markdown] with [map] applied to the name of every attachment link.
String mapNoteFileLabels(String markdown, String Function(String label) map) =>
    markdown.replaceAllMapped(
      _fileLink(),
      (m) => '[${map(m.group(1)!)}](/api/v1/files/${m.group(2)}/content)',
    );

/// The files linked from [markdown], in the shape of a `data.files` entry.
List<Map<String, dynamic>> noteLinkedFiles(String markdown) {
  final files = <String, Map<String, dynamic>>{};
  for (final match in _fileLink().allMatches(markdown)) {
    final id = match.group(2)!;
    final name = match
        .group(1)!
        .replaceAllMapped(RegExp(r'\\(.)'), (m) => m.group(1)!);
    files[id] = <String, dynamic>{
      'type': 'file',
      'id': id,
      'name': name.isEmpty ? id : name,
    };
  }
  return files.values.toList();
}

/// [markdown] with a link to the file [id] as its last paragraph; unchanged
/// when it already links it.
String appendNoteFileLink(
  String markdown, {
  required String id,
  required String name,
}) {
  if (_fileLink(RegExp.escape(id)).hasMatch(markdown)) return markdown;
  // Brackets would end the label early; the server drops them too.
  final label = name.replaceAll(RegExp(r'[\[\]\\\r\n]'), '');
  final link = '[$label](/api/v1/files/$id/content)';
  final body = markdown.trimRight();
  return body.isEmpty ? '$link\n' : '$body\n\n$link\n';
}

/// [markdown] without the links to the file [id]. Only the link goes: the text
/// around it stays, and a line that held nothing else goes with it.
String removeNoteFileLink(String markdown, String id) {
  final link = _fileLink(RegExp.escape(id));
  if (!link.hasMatch(markdown)) return markdown;
  final lines = <String>[];
  var removedLine = false;
  for (final line in markdown.split('\n')) {
    final stripped = line.replaceAll(link, '');
    if (stripped != line && stripped.trim().isEmpty) {
      removedLine = true;
      continue;
    }
    // Do not leave the two blank lines that framed the removed one.
    if (removedLine &&
        stripped.trim().isEmpty &&
        (lines.isEmpty || lines.last.trim().isEmpty)) {
      continue;
    }
    removedLine = false;
    lines.add(stripped);
  }
  final result = lines.join('\n').trimRight();
  return result.isEmpty ? '' : '$result\n';
}
