import 'dart:typed_data';

/// Remove metadados identificáveis (EXIF, XMP, IPTC, comentários e chunks
/// informativos) de imagens JPEG e PNG antes de armazená-las ou enviá-las
/// (RNF02 — LGPD).
Uint8List stripImageMetadata(Uint8List bytes) {
  if (_isJpeg(bytes)) return _stripJpegMetadata(bytes);
  if (_isPng(bytes)) return _stripPngMetadata(bytes);
  return bytes;
}

/// Verifica se a imagem ainda contém segmentos/chunks de metadados que devem
/// ser descartados antes do envio.
bool hasMetadataSegments(Uint8List bytes) {
  if (_isJpeg(bytes)) return _jpegHasMetadata(bytes);
  if (_isPng(bytes)) return _pngHasMetadata(bytes);
  return false;
}

bool _isJpeg(Uint8List bytes) =>
    bytes.length >= 2 && bytes[0] == 0xFF && bytes[1] == 0xD8;

bool _isPng(Uint8List bytes) {
  if (bytes.length < 8) return false;
  const sig = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
  for (var i = 0; i < sig.length; i++) {
    if (bytes[i] != sig[i]) return false;
  }
  return true;
}

bool _isStandaloneMarker(int marker) =>
    marker == 0x01 ||
    marker == 0xD8 ||
    marker == 0xD9 ||
    (marker >= 0xD0 && marker <= 0xD7);

bool _isMetadataJpegSegment(int marker, Uint8List bytes, int dataStart, int length) {
  if (marker == 0xE1 || marker == 0xEC || marker == 0xED || marker == 0xFE) {
    return true;
  }
  if (marker >= 0xE0 && marker <= 0xEF && length >= 8) {
    // Exif\0\0 logo após os 2 bytes de comprimento.
    final start = dataStart + 2;
    return bytes[start] == 0x45 &&
        bytes[start + 1] == 0x78 &&
        bytes[start + 2] == 0x69 &&
        bytes[start + 3] == 0x66 &&
        bytes[start + 4] == 0x00 &&
        bytes[start + 5] == 0x00;
  }
  return false;
}

Uint8List _stripJpegMetadata(Uint8List bytes) {
  final out = BytesBuilder(copy: false);
  out.add(bytes.sublist(0, 2)); // SOI

  var i = 2;
  while (i < bytes.length) {
    if (bytes[i] != 0xFF) {
      out.add(bytes.sublist(i));
      break;
    }

    var markerPos = i + 1;
    while (markerPos < bytes.length && bytes[markerPos] == 0xFF) {
      markerPos++;
    }
    if (markerPos >= bytes.length) {
      out.add(bytes.sublist(i));
      break;
    }

    final marker = bytes[markerPos];
    if (marker == 0xDA) {
      // SOS inicia os dados comprimidos da imagem até o EOI; mantém intacto.
      out.add(bytes.sublist(i));
      break;
    }

    if (_isStandaloneMarker(marker)) {
      out.add([0xFF, marker]);
      i = markerPos + 1;
      if (marker == 0xD9) break;
      continue;
    }

    final lenPos = markerPos + 1;
    if (lenPos + 1 >= bytes.length) {
      out.add(bytes.sublist(i));
      break;
    }

    final segmentLength = (bytes[lenPos] << 8) | bytes[lenPos + 1];
    final segmentEnd = lenPos + segmentLength;
    if (segmentLength < 2 || segmentEnd > bytes.length) {
      out.add(bytes.sublist(i));
      break;
    }

    if (!_isMetadataJpegSegment(marker, bytes, lenPos, segmentLength)) {
      out.add([0xFF, marker]);
      out.add(bytes.sublist(lenPos, segmentEnd));
    }
    i = segmentEnd;
  }

  return out.takeBytes();
}

bool _jpegHasMetadata(Uint8List bytes) {
  var i = 2;
  while (i < bytes.length) {
    if (bytes[i] != 0xFF) break;
    var markerPos = i + 1;
    while (markerPos < bytes.length && bytes[markerPos] == 0xFF) {
      markerPos++;
    }
    if (markerPos >= bytes.length) break;

    final marker = bytes[markerPos];
    if (marker == 0xDA || marker == 0xD9) break;
    if (_isStandaloneMarker(marker)) {
      i = markerPos + 1;
      continue;
    }

    final lenPos = markerPos + 1;
    if (lenPos + 1 >= bytes.length) break;
    final segmentLength = (bytes[lenPos] << 8) | bytes[lenPos + 1];
    final segmentEnd = lenPos + segmentLength;
    if (segmentLength < 2 || segmentEnd > bytes.length) break;

    if (_isMetadataJpegSegment(marker, bytes, lenPos, segmentLength)) {
      return true;
    }
    i = segmentEnd;
  }
  return false;
}

const _pngMetadataChunks = {'eXIf', 'tEXt', 'zTXt', 'iTXt', 'tIME'};

Uint8List _stripPngMetadata(Uint8List bytes) {
  final out = BytesBuilder(copy: false);
  out.add(bytes.sublist(0, 8));

  var offset = 8;
  while (offset + 12 <= bytes.length) {
    final length =
        (bytes[offset] << 24) |
        (bytes[offset + 1] << 16) |
        (bytes[offset + 2] << 8) |
        bytes[offset + 3];
    final chunkEnd = offset + 12 + length;
    if (length < 0 || chunkEnd > bytes.length) {
      out.add(bytes.sublist(offset));
      break;
    }

    final chunkType = String.fromCharCodes(bytes.sublist(offset + 4, offset + 8));
    if (!_pngMetadataChunks.contains(chunkType)) {
      out.add(bytes.sublist(offset, chunkEnd));
    }
    offset = chunkEnd;
    if (chunkType == 'IEND') break;
  }

  return out.takeBytes();
}

bool _pngHasMetadata(Uint8List bytes) {
  var offset = 8;
  while (offset + 12 <= bytes.length) {
    final length =
        (bytes[offset] << 24) |
        (bytes[offset + 1] << 16) |
        (bytes[offset + 2] << 8) |
        bytes[offset + 3];
    final chunkEnd = offset + 12 + length;
    if (length < 0 || chunkEnd > bytes.length) break;

    final chunkType = String.fromCharCodes(bytes.sublist(offset + 4, offset + 8));
    if (_pngMetadataChunks.contains(chunkType)) return true;
    offset = chunkEnd;
    if (chunkType == 'IEND') break;
  }
  return false;
}
