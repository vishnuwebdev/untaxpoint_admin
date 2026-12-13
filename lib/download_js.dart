import 'dart:js_interop';
import 'dart:typed_data';

@JS('utpDownload')
external void _download(JSUint8Array bytes, JSString name, JSString mime);

/// Saves [bytes] as a browser download (helper in web/index.html).
void downloadFile(Uint8List bytes, String name, String mime) => _download(bytes.toJS, name.toJS, mime.toJS);
