import 'package:parchment/parchment.dart';
import 'package:parchment/codecs.dart';

import 'package:conduit_core/features/notes/utils/note_attachment_links.dart';
import 'package:conduit_core/utils/debug_logger.dart';

/// Conversion helpers between a note's canonical markdown (`content.md`, the
/// interchange format shared with the Open WebUI web client) and the
/// [ParchmentDocument] model edited by Fleather.
///
/// Markdown stays the source of truth: notes are stored as `content.md` while
/// `content.html` is left empty and `content.json` is left null so notes authored
/// or edited on the web (TipTap) remain fully compatible. These helpers wrap the
/// `parchment` codecs and centralise the best-effort failure handling, since
/// decoding is lossy and may choke on markdown constructs the codec does not
/// model (e.g. web-authored content or AI-enhanced output).

/// Decodes [markdown] into a [ParchmentDocument].
///
/// Falls back to a plain-text document (and ultimately an empty document) if the
/// markdown cannot be parsed, so the editor never fails to open a note.
ParchmentDocument documentFromMarkdown(String markdown) {
  if (markdown.trim().isEmpty) {
    return ParchmentDocument();
  }
  try {
    return _decodeKeepingFileNames(markdown);
  } catch (e, st) {
    DebugLogger.error(
      'Failed to decode note markdown to document; falling back to plain text',
      scope: 'notes/codec',
      error: e,
      stackTrace: st,
    );
    return _plainTextDocument(markdown);
  }
}

/// Markdown's style markers, and the private-use characters they travel as.
const _markers = {'*': '\uE000', '_': '\uE001', '`': '\uE002', '~': '\uE003'};

/// Parchment reads styles before links, so `a_b_c.pdf` as an attachment's
/// name would lose its underscores and stop being a link. The markers in
/// those names are hidden from the codec and put back afterwards.
ParchmentDocument _decodeKeepingFileNames(String markdown) {
  final hidden = mapNoteFileLabels(markdown, (label) {
    var result = label;
    _markers.forEach((marker, stand) {
      result = result.replaceAll(marker, stand);
    });
    return result;
  });
  final document = parchmentMarkdown.decode(hidden);
  if (hidden == markdown) return document;
  return ParchmentDocument.fromJson([
    for (final operation in document.toDelta().toList())
      {
        ...operation.toJson(),
        if (operation.data case final String text)
          'insert': _markers.entries.fold(
            text,
            (value, entry) => value.replaceAll(entry.value, entry.key),
          ),
      },
  ]);
}

/// Encodes [document] back to markdown for `content.md`.
String markdownFromDocument(ParchmentDocument document) {
  try {
    return parchmentMarkdown.encode(document);
  } catch (e, st) {
    DebugLogger.error(
      'Failed to encode note document to markdown; falling back to plain text',
      scope: 'notes/codec',
      error: e,
      stackTrace: st,
    );
    return document.toPlainText();
  }
}

/// Builds a document containing [text] as a single unformatted block.
///
/// A Parchment delta must always end with a line break, so one is appended when
/// missing.
ParchmentDocument _plainTextDocument(String text) {
  final normalized = text.endsWith('\n') ? text : '$text\n';
  return ParchmentDocument.fromDelta(Delta()..insert(normalized));
}
