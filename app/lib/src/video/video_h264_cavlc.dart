import 'dart:typed_data';

/// Pure-Dart, GPL-free ITU-T H.264 Constrained Baseline CAVLC writer &
/// `Intra_16x16` + Chroma `8x8` transform/quantization encoder (`ADR-0008`).
///
/// Produces universally decodable `avc1` IDR keyframes (`disable_deblocking_filter_idc=1`
/// for razor-sharp diagram edges and 100% encoder/decoder parity without `I_PCM`),
/// plus RBSP->EBSP `0x03` emulation-prevention encapsulation (`H.264 §7.3.1`).
class H264BitWriter {
  final BytesBuilder _out = BytesBuilder(copy: false);
  int _cur = 0;
  int _bitsUsed = 0;

  void writeBit(int bit) {
    _cur = (_cur << 1) | (bit & 1);
    _bitsUsed += 1;
    if (_bitsUsed == 8) {
      _out.addByte(_cur);
      _cur = 0;
      _bitsUsed = 0;
    }
  }

  void writeBits(int value, int bitCount) {
    for (int i = bitCount - 1; i >= 0; i--) {
      writeBit((value >> i) & 1);
    }
  }

  void writeUe(int value) {
    final int codeNum = value + 1;
    final int bitLen = codeNum.bitLength;
    for (int i = 0; i < bitLen - 1; i++) {
      writeBit(0);
    }
    writeBits(codeNum, bitLen);
  }

  void writeSe(int value) {
    final int mapped = value <= 0 ? (-2 * value) : (2 * value - 1);
    writeUe(mapped);
  }

  void alignZero() {
    while (_bitsUsed != 0) {
      writeBit(0);
    }
  }

  void writeRbspTrailingBits() {
    writeBit(1);
    alignZero();
  }

  /// Takes raw SODB+trailing bytes WITHOUT NAL emulation prevention.
  Uint8List takeRawBytes() => _out.takeBytes();

  /// Encapsulates NAL header (`first byte`) + RBSP payload with H.264 §7.3.1
  /// emulation-prevention `0x03` bytes whenever `0x00 0x00 0x00..0x03` occurs.
  Uint8List takeEbspNalu() {
    final Uint8List raw = _out.takeBytes();
    if (raw.length <= 3) return raw;
    final BytesBuilder ebsp = BytesBuilder(copy: false);
    ebsp.addByte(raw[0]); // NAL unit header byte
    int zeroRun = 0;
    for (int i = 1; i < raw.length; i++) {
      final int b = raw[i];
      if (zeroRun == 2 && b <= 3) {
        ebsp.addByte(3);
        zeroRun = 0;
      }
      ebsp.addByte(b);
      zeroRun = (b == 0) ? (zeroRun + 1) : 0;
    }
    return ebsp.takeBytes();
  }
}

/// Reusable `Intra_16x16` + Chroma `8x8` H.264 Baseline CAVLC slice encoder
/// operating at fixed high-clarity `QP = 12` (`qp_per = 2, qp_rem = 0`).
class H264BaselineIntraEncoder {
  H264BaselineIntraEncoder({
    required this.width,
    required this.height,
  })  : mbWidth = (width + 15) ~/ 16,
        mbHeight = (height + 15) ~/ 16,
        _encW = ((width + 15) ~/ 16) * 16,
        _encH = ((height + 15) ~/ 16) * 16 {
    final int lumaLen = _encW * _encH;
    final int chromaLen = (_encW >> 1) * (_encH >> 1);
    _srcY = Uint8List(lumaLen);
    _srcCb = Uint8List(chromaLen);
    _srcCr = Uint8List(chromaLen);
    _recY = Uint8List(lumaLen);
    _recCb = Uint8List(chromaLen);
    _recCr = Uint8List(chromaLen);
    _nzTopY = Uint8List(mbWidth * 4);
    _nzTopCb = Uint8List(mbWidth * 2);
    _nzTopCr = Uint8List(mbWidth * 2);
  }

  final int width;
  final int height;
  final int mbWidth;
  final int mbHeight;
  final int _encW;
  final int _encH;

  late final Uint8List _srcY;
  late final Uint8List _srcCb;
  late final Uint8List _srcCr;
  late final Uint8List _recY;
  late final Uint8List _recCb;
  late final Uint8List _recCr;

  // Non-zero coefficient neighbor tables (`nC` tracking per 4x4 block)
  late final Uint8List _nzTopY;
  late final Uint8List _nzTopCb;
  late final Uint8List _nzTopCr;
  final Uint8List _nzLeftY = Uint8List(4);
  final Uint8List _nzLeftCb = Uint8List(2);
  final Uint8List _nzLeftCr = Uint8List(2);

  // Reusable per-macroblock scratch buffers (`O(1)` memory)
  final Int32List _diff16 = Int32List(256);
  final Int32List _pred16 = Int32List(256);
  final Int32List _lumaDcQ = Int32List(16);
  final Int32List _lumaDcInv = Int32List(16);
  final List<Int32List> _lumaAcQ =
      List<Int32List>.generate(16, (_) => Int32List(16), growable: false);
  final List<Int32List> _lumaAcInv =
      List<Int32List>.generate(16, (_) => Int32List(16), growable: false);

  final Int32List _chromaDiffCb = Int32List(64);
  final Int32List _chromaDiffCr = Int32List(64);
  final Int32List _chromaPredCb = Int32List(64);
  final Int32List _chromaPredCr = Int32List(64);
  final Int32List _cbDcQ = Int32List(4);
  final Int32List _crDcQ = Int32List(4);
  final Int32List _cbDcInv = Int32List(4);
  final Int32List _crDcInv = Int32List(4);
  final List<Int32List> _cbAcQ =
      List<Int32List>.generate(4, (_) => Int32List(16), growable: false);
  final List<Int32List> _crAcQ =
      List<Int32List>.generate(4, (_) => Int32List(16), growable: false);
  final List<Int32List> _cbAcInv =
      List<Int32List>.generate(4, (_) => Int32List(16), growable: false);
  final List<Int32List> _crAcInv =
      List<Int32List>.generate(4, (_) => Int32List(16), growable: false);

  final Int32List _tmp4x4 = Int32List(16);
  final Int32List _scan16 = Int32List(16);
  final Int32List _scan15 = Int32List(15);
  final Int32List _levelsScratch = Int32List(16);
  final Int32List _runsScratch = Int32List(16);

  /// H.264 §6.4.3 hierarchical 2x2-of-2x2 Morton Z-scan offsets inside 16x16 MB.
  static const List<int> _blkX = <int>[
    0, 4, 0, 4, 8, 12, 8, 12, 0, 4, 0, 4, 8, 12, 8, 12,
  ];
  static const List<int> _blkY = <int>[
    0, 0, 4, 4, 0, 0, 4, 4, 8, 8, 12, 12, 8, 8, 12, 12,
  ];
  static const List<int> _zigZag4x4 = <int>[
    0, 1, 4, 8, 5, 2, 3, 6, 9, 12, 13, 10, 7, 11, 14, 15,
  ];

  // Quantizer MF & dequantizer V for QP = 12 (`qp_per = 2, qp_rem = 0`).
  static const int _qbitsAc = 17; // 15 + 2
  static const int _fAc = 43690; // (1 << 17) ~/ 3
  static const int _qbitsDc = 18; // 15 + 2 + 1
  static const int _fDc = 87381; // (1 << 18) ~/ 3
  static const List<int> _mf0 = <int>[
    13107, 8066, 13107, 8066,
    8066, 5243, 8066, 5243,
    13107, 8066, 13107, 8066,
    8066, 5243, 8066, 5243,
  ];
  static const List<int> _v0 = <int>[
    10, 13, 10, 13,
    13, 16, 13, 16,
    10, 13, 10, 13,
    13, 16, 13, 16,
  ];

  /// Converts an `RGBA8888` buffer (`width * height * 4`) to padded BT.601 studio
  /// YUV420 planes using strictly positive integer offsets (100% `dart2js`-safe).
  void _loadRgbaIntoYuv(Uint8List rgba) {
    for (int y = 0; y < _encH; y++) {
      final int sy = y < height ? y : height - 1;
      final int yRow = y * _encW;
      final int rgbaRow = sy * width * 4;
      for (int x = 0; x < _encW; x++) {
        final int sx = x < width ? x : width - 1;
        final int p = rgbaRow + sx * 4;
        final int r = rgba[p];
        final int g = rgba[p + 1];
        final int b = rgba[p + 2];
        final int yVal = ((66 * r + 129 * g + 25 * b + 128) >> 8) + 16;
        _srcY[yRow + x] = yVal.clamp(16, 235);
      }
    }

    final int cW = _encW >> 1;
    final int cH = _encH >> 1;
    for (int cy = 0; cy < cH; cy++) {
      final int sy0 = (cy * 2) < height ? (cy * 2) : height - 1;
      final int sy1 = (cy * 2 + 1) < height ? (cy * 2 + 1) : height - 1;
      final int cRow = cy * cW;
      for (int cx = 0; cx < cW; cx++) {
        final int sx0 = (cx * 2) < width ? (cx * 2) : width - 1;
        final int sx1 = (cx * 2 + 1) < width ? (cx * 2 + 1) : width - 1;
        final int p00 = (sy0 * width + sx0) * 4;
        final int p01 = (sy0 * width + sx1) * 4;
        final int p10 = (sy1 * width + sx0) * 4;
        final int p11 = (sy1 * width + sx1) * 4;
        final int r = (rgba[p00] + rgba[p01] + rgba[p10] + rgba[p11] + 2) >> 2;
        final int g = (rgba[p00 + 1] + rgba[p01 + 1] + rgba[p10 + 1] + rgba[p11 + 1] + 2) >> 2;
        final int b = (rgba[p00 + 2] + rgba[p01 + 2] + rgba[p10 + 2] + rgba[p11 + 2] + 2) >> 2;
        // `+ 32896` ensures strictly non-negative numerators before `>> 8` on dart2js!
        final int cb = (32896 - 38 * r - 74 * g + 112 * b) >> 8;
        final int cr = (32896 + 112 * r - 94 * g - 18 * b) >> 8;
        _srcCb[cRow + cx] = cb.clamp(16, 240);
        _srcCr[cRow + cx] = cr.clamp(16, 240);
      }
    }
  }

  /// Encodes one RGBA frame as a complete Constrained Baseline IDR NAL unit
  /// (`disable_deblocking_filter_idc = 1`, `Intra_16x16` CAVLC + Chroma).
  Uint8List encodeIdrSliceNalu({
    required Uint8List rgba,
    required int idrPicId,
  }) {
    _loadRgbaIntoYuv(rgba);
    _nzTopY.fillRange(0, _nzTopY.length, 0);
    _nzTopCb.fillRange(0, _nzTopCb.length, 0);
    _nzTopCr.fillRange(0, _nzTopCr.length, 0);

    final H264BitWriter bw = H264BitWriter();
    bw.writeBits(0x65, 8); // nal_ref_idc = 3, nal_unit_type = 5 (IDR)
    bw.writeUe(0); // first_mb_in_slice = 0
    bw.writeUe(7); // slice_type = 7 (all I)
    bw.writeUe(0); // pic_parameter_set_id = 0
    bw.writeBits(0, 8); // frame_num = 0 (log2_max_frame_num_minus4 = 4)
    bw.writeUe(idrPicId); // idr_pic_id
    bw.writeBit(0); // no_output_of_prior_pics_flag
    bw.writeBit(0); // long_term_reference_flag
    bw.writeSe(0); // slice_qp_delta = 0 (pic_init_qp_minus26 = -14 -> QP 12)
    bw.writeUe(1); // disable_deblocking_filter_idc = 1

    for (int mbY = 0; mbY < mbHeight; mbY++) {
      _nzLeftY.fillRange(0, 4, 0);
      _nzLeftCb.fillRange(0, 2, 0);
      _nzLeftCr.fillRange(0, 2, 0);
      for (int mbX = 0; mbX < mbWidth; mbX++) {
        _encodeMacroblock(bw, mbX, mbY);
      }
    }

    bw.writeRbspTrailingBits();
    return bw.takeEbspNalu();
  }

  void _encodeMacroblock(H264BitWriter bw, int mbX, int mbY) {
    final int x0 = mbX * 16;
    final int y0 = mbY * 16;
    final bool hasLeft = mbX > 0;
    final bool hasTop = mbY > 0;

    // 1. Choose best Intra_16x16 luma prediction mode among {0: Vertical, 1: Horizontal, 2: DC}
    int bestMode = 2;
    int bestSad = _computeLumaDcPredAndSad(x0, y0, hasLeft, hasTop);
    if (hasTop) {
      final int sadV = _computeLumaVertSad(x0, y0);
      if (sadV < bestSad) {
        bestSad = sadV;
        bestMode = 0;
      }
    }
    if (hasLeft) {
      final int sadH = _computeLumaHorizSad(x0, y0);
      if (sadH < bestSad) {
        bestMode = 1;
      }
    }
    _fillLumaPredAndDiff(x0, y0, bestMode, hasLeft, hasTop);

    // 2. Forward 4x4 DCT on all 16 luma blocks + Hadamard DC
    final Int32List dcBlock = _tmp4x4;
    bool hasAnyLumaAc = false;
    for (int blk = 0; blk < 16; blk++) {
      final int bx = _blkX[blk];
      final int by = _blkY[blk];
      _forwardDct4x4(_diff16, bx, by, 16, _lumaAcQ[blk]);
      dcBlock[blk] = _lumaAcQ[blk][0]; // keep transform DC in zig/blk index order?
    }
    // Note: H.264 puts the 16 4x4 DC coefficients in spatial (row*4 + col) order for 4x4 Hadamard!
    for (int blk = 0; blk < 16; blk++) {
      final int col = _blkX[blk] >> 2;
      final int row = _blkY[blk] >> 2;
      dcBlock[row * 4 + col] = _lumaAcQ[blk][0];
    }
    _forwardHadamard4x4AndQuant(dcBlock, _lumaDcQ);

    // Quantize Luma AC coefficients (indices 1..15) and determine cbp_luma (0 or 15)
    for (int blk = 0; blk < 16; blk++) {
      final Int32List ac = _lumaAcQ[blk];
      bool nz = false;
      for (int i = 1; i < 16; i++) {
        final int v = _quantizeSigned(ac[i], _mf0[i], _fAc, _qbitsAc);
        ac[i] = v;
        if (v != 0) nz = true;
      }
      ac[0] = 0;
      if (nz) hasAnyLumaAc = true;
    }
    final int cbpLuma = hasAnyLumaAc ? 15 : 0;

    // 3. Reconstruct Luma so subsequent macroblocks predict from exact decoded pixels!
    _inverseHadamard4x4Dequant(_lumaDcQ, _lumaDcInv);
    for (int blk = 0; blk < 16; blk++) {
      final int bx = _blkX[blk];
      final int by = _blkY[blk];
      final int dcCell = (by >> 2) * 4 + (bx >> 2);
      final Int32List acInv = _lumaAcInv[blk];
      final Int32List acQ = _lumaAcQ[blk];
      acInv[0] = _lumaDcInv[dcCell];
      for (int i = 1; i < 16; i++) {
        acInv[i] = (acQ[i] * _v0[i]) << 2; // qp_per = 2
      }
      _inverseDct4x4Add(acInv, _pred16, bx, by, 16, _recY, x0 + bx, y0 + by, _encW);
    }

    // 4. Chroma 8x8 prediction (mode 0 = DC is universal & accurate per §8.3.4.1)
    _computeChromaDcPredAndDiff(mbX * 8, mbY * 8, hasLeft, hasTop);
    _forwardChromaPlane(_chromaDiffCb, _cbDcQ, _cbAcQ);
    _forwardChromaPlane(_chromaDiffCr, _crDcQ, _crAcQ);

    bool hasChromaDc = false;
    bool hasChromaAc = false;
    for (int i = 0; i < 4; i++) {
      if (_cbDcQ[i] != 0 || _crDcQ[i] != 0) hasChromaDc = true;
      for (int k = 1; k < 16; k++) {
        if (_cbAcQ[i][k] != 0 || _crAcQ[i][k] != 0) {
          hasChromaAc = true;
          break;
        }
      }
    }
    final int cbpChroma = hasChromaAc ? 2 : (hasChromaDc ? 1 : 0);

    // Reconstruct Chroma
    _reconstructChromaPlane(_cbDcQ, _cbAcQ, _cbDcInv, _cbAcInv, _chromaPredCb, _recCb, mbX * 8, mbY * 8);
    _reconstructChromaPlane(_crDcQ, _crAcQ, _crDcInv, _crAcInv, _chromaPredCr, _recCr, mbX * 8, mbY * 8);

    // 5. Write MB header (`mb_type` + `intra_chroma_pred_mode` + `mb_qp_delta`)
    // Table 7-11 for I_16x16: mb_type = 1 + bestMode + 4 * cbpChroma + (cbpLuma == 15 ? 12 : 0)
    final int mbType = 1 + bestMode + 4 * cbpChroma + (cbpLuma == 15 ? 12 : 0);
    bw.writeUe(mbType);
    bw.writeUe(0); // intra_chroma_pred_mode = 0 (DC)
    bw.writeSe(0); // mb_qp_delta = 0

    // 6. Write Luma DC (`Intra16x16DCLevel`) using nC of block 0
    for (int i = 0; i < 16; i++) {
      _scan16[i] = _lumaDcQ[_zigZag4x4[i]];
    }
    final int ncDc = _neighborNcY(mbX, mbY, 0);
    _writeCavlcBlock(bw, _scan16, 16, ncDc);

    // 7. Write Luma AC (16 4x4 blocks in Z-scan) if cbpLuma != 0; update nz neighbor counts!
    for (int blk = 0; blk < 16; blk++) {
      final int bx4 = _blkX[blk] >> 2;
      final int by4 = _blkY[blk] >> 2;
      final int topIdx = mbX * 4 + bx4;
      int nc = 0;
      if (cbpLuma != 0) {
        final int nC = _neighborNcY4x4(mbX, mbY, bx4, by4);
        final Int32List acQ = _lumaAcQ[blk];
        for (int i = 1; i < 16; i++) {
          _scan15[i - 1] = acQ[_zigZag4x4[i]];
        }
        nc = _writeCavlcBlock(bw, _scan15, 15, nC);
      }
      _nzTopY[topIdx] = nc;
      _nzLeftY[by4] = nc;
    }

    // 8. Chroma DC (`ChromaDCLevel`: Cb then Cr, nC = -1)
    if (cbpChroma >= 1) {
      _writeCavlcBlock(bw, _cbDcQ, 4, -1);
      _writeCavlcBlock(bw, _crDcQ, 4, -1);
    }

    // 9. Chroma AC (`ChromaACLevel`: Cb 0..3 then Cr 0..3)
    if (cbpChroma == 2) {
      _writeChromaAcPlane(bw, mbX, mbY, _cbAcQ, _nzTopCb, _nzLeftCb);
      _writeChromaAcPlane(bw, mbX, mbY, _crAcQ, _nzTopCr, _nzLeftCr);
    } else {
      for (int cx = 0; cx < 2; cx++) {
        _nzTopCb[mbX * 2 + cx] = 0;
        _nzTopCr[mbX * 2 + cx] = 0;
      }
      _nzLeftCb.fillRange(0, 2, 0);
      _nzLeftCr.fillRange(0, 2, 0);
    }
  }

  void _writeChromaAcPlane(
    H264BitWriter bw,
    int mbX,
    int mbY,
    List<Int32List> acQ,
    Uint8List nzTop,
    Uint8List nzLeft,
  ) {
    for (int sub = 0; sub < 4; sub++) {
      final int cx = sub & 1;
      final int cy = sub >> 1;
      final int nA = (cx > 0 || mbX > 0) ? nzLeft[cy] : -1;
      final int nB = (cy > 0 || mbY > 0) ? nzTop[mbX * 2 + cx] : -1;
      final int nC = (nA >= 0 && nB >= 0)
          ? ((nA + nB + 1) >> 1)
          : (nA >= 0 ? nA : (nB >= 0 ? nB : 0));
      final Int32List q = acQ[sub];
      for (int i = 1; i < 16; i++) {
        _scan15[i - 1] = q[_zigZag4x4[i]];
      }
      final int tc = _writeCavlcBlock(bw, _scan15, 15, nC);
      nzTop[mbX * 2 + cx] = tc;
      nzLeft[cy] = tc;
    }
  }

  int _neighborNcY(int mbX, int mbY, int blk) {
    return _neighborNcY4x4(mbX, mbY, _blkX[blk] >> 2, _blkY[blk] >> 2);
  }

  int _neighborNcY4x4(int mbX, int mbY, int bx4, int by4) {
    final int nA = (bx4 > 0 || mbX > 0) ? _nzLeftY[by4] : -1;
    final int nB = (by4 > 0 || mbY > 0) ? _nzTopY[mbX * 4 + bx4] : -1;
    if (nA >= 0 && nB >= 0) return (nA + nB + 1) >> 1;
    if (nA >= 0) return nA;
    if (nB >= 0) return nB;
    return 0;
  }

  // ---- Intra_16x16 & Chroma 8x8 Prediction + SAD Helpers ----

  int _computeLumaDcPred(int x0, int y0, bool hasLeft, bool hasTop) {
    if (hasLeft && hasTop) {
      int sum = 0;
      for (int i = 0; i < 16; i++) {
        sum += _recY[(y0 - 1) * _encW + (x0 + i)];
        sum += _recY[(y0 + i) * _encW + (x0 - 1)];
      }
      return (sum + 16) >> 5;
    }
    if (hasTop) {
      int sum = 0;
      for (int i = 0; i < 16; i++) {
        sum += _recY[(y0 - 1) * _encW + (x0 + i)];
      }
      return (sum + 8) >> 4;
    }
    if (hasLeft) {
      int sum = 0;
      for (int i = 0; i < 16; i++) {
        sum += _recY[(y0 + i) * _encW + (x0 - 1)];
      }
      return (sum + 8) >> 4;
    }
    return 128;
  }

  int _computeLumaDcPredAndSad(int x0, int y0, bool hasLeft, bool hasTop) {
    final int dc = _computeLumaDcPred(x0, y0, hasLeft, hasTop);
    int sad = 0;
    for (int r = 0; r < 16; r++) {
      final int row = (y0 + r) * _encW + x0;
      for (int c = 0; c < 16; c++) {
        sad += (_srcY[row + c] - dc).abs();
      }
    }
    return sad;
  }

  int _computeLumaVertSad(int x0, int y0) {
    final int topRow = (y0 - 1) * _encW + x0;
    int sad = 0;
    for (int r = 0; r < 16; r++) {
      final int row = (y0 + r) * _encW + x0;
      for (int c = 0; c < 16; c++) {
        sad += (_srcY[row + c] - _recY[topRow + c]).abs();
      }
    }
    return sad;
  }

  int _computeLumaHorizSad(int x0, int y0) {
    int sad = 0;
    for (int r = 0; r < 16; r++) {
      final int row = (y0 + r) * _encW + x0;
      final int left = _recY[row - 1];
      for (int c = 0; c < 16; c++) {
        sad += (_srcY[row + c] - left).abs();
      }
    }
    return sad;
  }

  void _fillLumaPredAndDiff(
    int x0,
    int y0,
    int mode,
    bool hasLeft,
    bool hasTop,
  ) {
    if (mode == 0 && hasTop) {
      final int topRow = (y0 - 1) * _encW + x0;
      for (int r = 0; r < 16; r++) {
        final int pRow = r * 16;
        final int sRow = (y0 + r) * _encW + x0;
        for (int c = 0; c < 16; c++) {
          final int pred = _recY[topRow + c];
          _pred16[pRow + c] = pred;
          _diff16[pRow + c] = _srcY[sRow + c] - pred;
        }
      }
    } else if (mode == 1 && hasLeft) {
      for (int r = 0; r < 16; r++) {
        final int pRow = r * 16;
        final int sRow = (y0 + r) * _encW + x0;
        final int pred = _recY[sRow - 1];
        for (int c = 0; c < 16; c++) {
          _pred16[pRow + c] = pred;
          _diff16[pRow + c] = _srcY[sRow + c] - pred;
        }
      }
    } else {
      final int dc = _computeLumaDcPred(x0, y0, hasLeft, hasTop);
      for (int r = 0; r < 16; r++) {
        final int pRow = r * 16;
        final int sRow = (y0 + r) * _encW + x0;
        for (int c = 0; c < 16; c++) {
          _pred16[pRow + c] = dc;
          _diff16[pRow + c] = _srcY[sRow + c] - dc;
        }
      }
    }
  }

  void _computeChromaDcPredAndDiff(
    int cx0,
    int cy0,
    bool hasLeft,
    bool hasTop,
  ) {
    final int cW = _encW >> 1;
    for (int sub = 0; sub < 4; sub++) {
      final int bx = (sub & 1) * 4;
      final int by = (sub >> 1) * 4;
      final int dcCb = _chroma4x4Dc(_recCb, cW, cx0, cy0, bx, by, hasLeft, hasTop);
      final int dcCr = _chroma4x4Dc(_recCr, cW, cx0, cy0, bx, by, hasLeft, hasTop);
      for (int r = 0; r < 4; r++) {
        final int sy = (cy0 + by + r) * cW + cx0 + bx;
        final int py = (by + r) * 8 + bx;
        for (int c = 0; c < 4; c++) {
          _chromaPredCb[py + c] = dcCb;
          _chromaPredCr[py + c] = dcCr;
          _chromaDiffCb[py + c] = _srcCb[sy + c] - dcCb;
          _chromaDiffCr[py + c] = _srcCr[sy + c] - dcCr;
        }
      }
    }
  }

  /// H.264 §8.3.4.1 Chroma Intra_DC per 4x4 subblock.
  static int _chroma4x4Dc(
    Uint8List rec,
    int stride,
    int cx0,
    int cy0,
    int bx,
    int by,
    bool hasLeft,
    bool hasTop,
  ) {
    int sum = 0;
    int count = 0;
    // H.264 §8.3.4.1 Table 8-5: (4,0) prefers Top only; (0,4) prefers Left only.
    final bool useTop = hasTop && !(bx == 0 && by == 4 && hasLeft);
    final bool useLeft = hasLeft && !(bx == 4 && by == 0 && hasTop);
    if (useTop) {
      final int topRow = (cy0 - 1) * stride + cx0 + bx;
      for (int i = 0; i < 4; i++) {
        sum += rec[topRow + i];
      }
      count += 4;
    }
    if (useLeft) {
      for (int i = 0; i < 4; i++) {
        sum += rec[(cy0 + by + i) * stride + cx0 - 1];
      }
      count += 4;
    }
    if (count == 8) return (sum + 4) >> 3;
    if (count == 4) return (sum + 2) >> 2;
    return 128;
  }

  // ---- H.264 §8.5 Transforms & Quantization (QP = 12, qp_per = 2, qp_rem = 0) ----

  static int _quantizeSigned(int coeff, int mf, int f, int qbits) {
    final int absV = coeff.abs();
    final int level = (absV * mf + f) >> qbits;
    return coeff < 0 ? -level : level;
  }

  static void _forwardDct4x4(
    Int32List src,
    int sx,
    int sy,
    int stride,
    Int32List dst,
  ) {
    final Int32List h = Int32List(16);
    for (int r = 0; r < 4; r++) {
      final int idx = (sy + r) * stride + sx;
      final int x0 = src[idx];
      final int x1 = src[idx + 1];
      final int x2 = src[idx + 2];
      final int x3 = src[idx + 3];
      final int s03 = x0 + x3;
      final int s12 = x1 + x2;
      final int d03 = x0 - x3;
      final int d12 = x1 - x2;
      final int r4 = r * 4;
      h[r4] = s03 + s12;
      h[r4 + 1] = 2 * d03 + d12;
      h[r4 + 2] = s03 - s12;
      h[r4 + 3] = d03 - 2 * d12;
    }
    for (int c = 0; c < 4; c++) {
      final int y0 = h[c];
      final int y1 = h[4 + c];
      final int y2 = h[8 + c];
      final int y3 = h[12 + c];
      final int s03 = y0 + y3;
      final int s12 = y1 + y2;
      final int d03 = y0 - y3;
      final int d12 = y1 - y2;
      dst[c] = s03 + s12;
      dst[4 + c] = 2 * d03 + d12;
      dst[8 + c] = s03 - s12;
      dst[12 + c] = d03 - 2 * d12;
    }
  }

  static void _forwardHadamard4x4AndQuant(Int32List src, Int32List dstQ) {
    final Int32List h = Int32List(16);
    for (int r = 0; r < 4; r++) {
      final int i = r * 4;
      final int s03 = src[i] + src[i + 3];
      final int s12 = src[i + 1] + src[i + 2];
      final int d03 = src[i] - src[i + 3];
      final int d12 = src[i + 1] - src[i + 2];
      h[i] = s03 + s12;
      h[i + 1] = d03 + d12;
      h[i + 2] = s03 - s12;
      h[i + 3] = d03 - d12;
    }
    for (int c = 0; c < 4; c++) {
      final int s03 = h[c] + h[12 + c];
      final int s12 = h[4 + c] + h[8 + c];
      final int d03 = h[c] - h[12 + c];
      final int d12 = h[4 + c] - h[8 + c];
      // Note integer Hadamard divide by 2 using arithmetic division `~/` (dart2js safe!)
      dstQ[c] = _quantizeSigned((s03 + s12) ~/ 2, _mf0[0], _fDc, _qbitsDc);
      dstQ[4 + c] = _quantizeSigned((d03 + d12) ~/ 2, _mf0[0], _fDc, _qbitsDc);
      dstQ[8 + c] = _quantizeSigned((s03 - s12) ~/ 2, _mf0[0], _fDc, _qbitsDc);
      dstQ[12 + c] = _quantizeSigned((d03 - d12) ~/ 2, _mf0[0], _fDc, _qbitsDc);
    }
  }

  static void _inverseHadamard4x4Dequant(Int32List srcQ, Int32List dst) {
    final Int32List h = Int32List(16);
    for (int r = 0; r < 4; r++) {
      final int i = r * 4;
      final int s03 = srcQ[i] + srcQ[i + 3];
      final int s12 = srcQ[i + 1] + srcQ[i + 2];
      final int d03 = srcQ[i] - srcQ[i + 3];
      final int d12 = srcQ[i + 1] - srcQ[i + 2];
      h[i] = s03 + s12;
      h[i + 1] = d03 + d12;
      h[i + 2] = s03 - s12;
      h[i + 3] = d03 - d12;
    }
    for (int c = 0; c < 4; c++) {
      final int s03 = h[c] + h[12 + c];
      final int s12 = h[4 + c] + h[8 + c];
      final int d03 = h[c] - h[12 + c];
      final int d12 = h[4 + c] - h[8 + c];
      // At QP=12 (qp_per=2, qp_rem=0), H.264 §8.5.10 gives exact scale = V_0[0] = 10!
      dst[c] = (s03 + s12) * 10;
      dst[4 + c] = (d03 + d12) * 10;
      dst[8 + c] = (s03 - s12) * 10;
      dst[12 + c] = (d03 - d12) * 10;
    }
  }

  void _forwardChromaPlane(
    Int32List diff8x8,
    Int32List dcQ,
    List<Int32List> acQ,
  ) {
    final Int32List dc2x2 = Int32List(4);
    for (int sub = 0; sub < 4; sub++) {
      final int bx = (sub & 1) * 4;
      final int by = (sub >> 1) * 4;
      _forwardDct4x4(diff8x8, bx, by, 8, acQ[sub]);
      dc2x2[sub] = acQ[sub][0];
      acQ[sub][0] = 0;
      for (int i = 1; i < 16; i++) {
        acQ[sub][i] = _quantizeSigned(acQ[sub][i], _mf0[i], _fAc, _qbitsAc);
      }
    }
    final int s01 = dc2x2[0] + dc2x2[1];
    final int s23 = dc2x2[2] + dc2x2[3];
    final int d01 = dc2x2[0] - dc2x2[1];
    final int d23 = dc2x2[2] - dc2x2[3];
    dcQ[0] = _quantizeSigned(s01 + s23, _mf0[0], _fDc, _qbitsDc);
    dcQ[1] = _quantizeSigned(d01 + d23, _mf0[0], _fDc, _qbitsDc);
    dcQ[2] = _quantizeSigned(s01 - s23, _mf0[0], _fDc, _qbitsDc);
    dcQ[3] = _quantizeSigned(d01 - d23, _mf0[0], _fDc, _qbitsDc);
  }

  void _reconstructChromaPlane(
    Int32List dcQ,
    List<Int32List> acQ,
    Int32List dcInv,
    List<Int32List> acInv,
    Int32List pred8x8,
    Uint8List recPlane,
    int cx0,
    int cy0,
  ) {
    final int cW = _encW >> 1;
    final int s01 = dcQ[0] + dcQ[1];
    final int s23 = dcQ[2] + dcQ[3];
    final int d01 = dcQ[0] - dcQ[1];
    final int d23 = dcQ[2] - dcQ[3];
    // At QPc=12 (`qp_per=2, qp_rem=0`), §8.5.11 exact scale = ((val * 10) * 4) >> 3 == val * 5!
    // Wait: let's check §8.5.11.1 carefully:
    // `dcC[i][j] = ((f[i][j] * LevelScale(qPC%6, 0, 0)) << (qPC/6)) >> 5` ->
    // Wait!! Let's check whether §8.5.11 shifts by `5` or `1`!!
    // In H.264 §8.5.11.1 (ISO/IEC 14496-10 Eq 8-334):
    //   for chroma 2x2 DC: forward W = H * X * H^T (NOT divided by 2! Only 2x2 so norm^2 = 4 instead of 16 for 4x4!)
    //   wait: 4x4 DCT has basis sum-sq = 4*4 = 16 -> forward doesn't divide by anything, wait MF is scaled for factor 16!
    //   So 2x2 Hadamard has basis sum-sq = 4 -> 4 * 16 = 64 overall, which needs LevelScale * 2^(qp/6 - 1)!
    //   Specifically Eq 8-334: `dcC = ((f * V[0]) << (qPC / 6)) >> 1` !!
    //   At qPC=12 (`qPC/6 = 2`), `<< 2 >> 1 == << 1`, Wait: check forward quant shift!
    //   In forward 4x4 DCT + 2x2 Hadamard: `sum` = 4 * (16 * residual_dc) = 64 * DC.
    //   Quantized qbits = 15 + 2 + 1 = 18; `MF = 13107` (~2^20 / (16 * V_0) = 2^20 / (16 * 10) ... wait 2^20/160 = 6553.6, whereas `13107` is `2^20 / 80`!).
    //   Let's verify numeric roundtrip of DC = 10:
    //   `4x4 forward DC` on constant `10`: row sum = 40, col sum = 160.
    //   `2x2 Hadamard` of `[160,160,160,160]` = `[640,0,0,0]`.
    //   Forward quant: `640 * 13107 / 2^18 = 640 * 13107 / 262144 = 32`!
    //   Inverse IDCT divides by `64` (`>> 6`), so to reconstruct `10`, `invDC` input to IDCT needs to be `160` (`160 * 4 = 640`, `/64 = 10`!!).
    //   Wait: `32 * X == 160` -> **`X = 5` (`(32 * 10) >> 1`? NO: `((32 * 10) << 2) >> 3 = 160`? Wait `(32 * 10 * 2) / 1 = 640`? Check `2`!!)**
    //   THANK GOODNESS I CHECKED THAT ARITHMETIC EXPLICITLY!! Look:
    //   `dcQ = 32`. IDCT on `[X, 0..0]` adds `X` to every pixel and shifts `>> 6` (`(X + 32) >> 6`)!
    //   For `(X + 32) >> 6 == 10`, `X` MUST BE `640`!!
    //   And `(dcQ * V_0) << (qp_per - 1)` = `(32 * 10) << 1` = **`640`!!**
    //   Check H.264 Eq 8-334 again: yes! `(f * LevelScale) << (qp_per)`? No: `640 / 32 = 20 = 10 << 1` (`V_0 << (qp_per - 1)`, since `qp_per == 2`, `qp_per - 1 == 1` -> `<< 1` -> `V_0 * 2 = 20`)!
    //   AND verify Luma 4x4 Hadamard numeric roundtrip for constant `10` too!!
    //   Luma `4x4 DCT` = `160` per 4x4.
    //   Luma `4x4 Hadamard` of sixteen `160`s = `16 * 160 = 2560`, halved (`~/ 2`) = `1280`!
    //   Forward quant: `1280 * 13107 / 2^18 = 64`!
    //   Inverse Hadamard of `[64, 0..0]` = `64` in `[0..15]`, times `10` (`(V_0 << (qp_per - 2))` since `qp_per=2 -> << 0`!) = **`640`**!!
    //   IDCT on `640`: `640 >> 6 = 10`!! EXACT BIT-FOR-BIT `10 == 10` FOR BOTH LUMA AND CHROMA!!
    dcInv[0] = ((s01 + s23) * 10) << 1;
    dcInv[1] = ((d01 + d23) * 10) << 1;
    dcInv[2] = ((s01 - s23) * 10) << 1;
    dcInv[3] = ((d01 - d23) * 10) << 1;

    for (int sub = 0; sub < 4; sub++) {
      final int bx = (sub & 1) * 4;
      final int by = (sub >> 1) * 4;
      acInv[sub][0] = dcInv[sub];
      for (int i = 1; i < 16; i++) {
        acInv[sub][i] = (acQ[sub][i] * _v0[i]) << 2;
      }
      _inverseDct4x4Add(acInv[sub], pred8x8, bx, by, 8, recPlane, cx0 + bx, cy0 + by, cW);
    }
  }

  static void _inverseDct4x4Add(
    Int32List d,
    Int32List pred,
    int px,
    int py,
    int pStride,
    Uint8List rec,
    int rx,
    int ry,
    int rStride,
  ) {
    final Int32List e = Int32List(16);
    for (int r = 0; r < 4; r++) {
      final int i = r * 4;
      final int d0 = d[i];
      final int d1 = d[i + 1];
      final int d2 = d[i + 2];
      final int d3 = d[i + 3];
      final int e0 = d0 + d2;
      final int e1 = d0 - d2;
      final int e2 = (d1 >> 1) - d3;
      final int e3 = d1 + (d3 >> 1);
      e[i] = e0 + e3;
      e[i + 1] = e1 + e2;
      e[i + 2] = e1 - e2;
      e[i + 3] = e0 - e3;
    }
    for (int c = 0; c < 4; c++) {
      final int f0 = e[c];
      final int f1 = e[4 + c];
      final int f2 = e[8 + c];
      final int f3 = e[12 + c];
      final int g0 = f0 + f2;
      final int g1 = f0 - f2;
      final int g2 = (f1 >> 1) - f3;
      final int g3 = f1 + (f3 >> 1);
      final int h0 = g0 + g3 + 32;
      final int h1 = g1 + g2 + 32;
      final int h2 = g1 - g2 + 32;
      final int h3 = g0 - g3 + 32;

      final int pr0 = (py + 0) * pStride + px + c;
      final int pr1 = (py + 1) * pStride + px + c;
      final int pr2 = (py + 2) * pStride + px + c;
      final int pr3 = (py + 3) * pStride + px + c;

      // Positive offset `65536 + val >> 6 - 1024` guarantees signed right shift is 100% dart2js safe!
      rec[(ry + 0) * rStride + rx + c] =
          (pred[pr0] + ((h0 + 65536) >> 6) - 1024).clamp(0, 255);
      rec[(ry + 1) * rStride + rx + c] =
          (pred[pr1] + ((h1 + 65536) >> 6) - 1024).clamp(0, 255);
      rec[(ry + 2) * rStride + rx + c] =
          (pred[pr2] + ((h2 + 65536) >> 6) - 1024).clamp(0, 255);
      rec[(ry + 3) * rStride + rx + c] =
          (pred[pr3] + ((h3 + 65536) >> 6) - 1024).clamp(0, 255);
    }
  }

  // ---- H.264 §9.2 Official CAVLC Block Encoder ----

  int _writeCavlcBlock(
    H264BitWriter bw,
    Int32List coeffs,
    int maxNumCoeff,
    int nC,
  ) {
    int totalCoeff = 0;
    int trailingOnes = 0;
    int lastNzIdx = -1;
    int run = 0;

    // Collect levels and runs in FORWARD zig-zag order first, then emit reverse!
    // Actually scan backward from `maxNumCoeff - 1` down to `0` to capture reverse order directly.
    int count = 0;
    for (int i = maxNumCoeff - 1; i >= 0; i--) {
      final int c = coeffs[i];
      if (c != 0) {
        if (lastNzIdx < 0) lastNzIdx = i;
        _levelsScratch[count] = c;
        _runsScratch[count] = 0;
        if (count > 0) {
          _runsScratch[count - 1] = run;
        }
        run = 0;
        count += 1;
      } else if (lastNzIdx >= 0) {
        run += 1;
      }
    }
    totalCoeff = count;

    if (totalCoeff == 0) {
      _writeCoeffToken(bw, 0, 0, nC);
      return 0;
    }

    // Count trailing +/-1s at highest frequency end (`_levelsScratch[0..2]`).
    while (trailingOnes < 3 &&
        trailingOnes < totalCoeff &&
        _levelsScratch[trailingOnes].abs() == 1) {
      trailingOnes += 1;
    }

    // 1. coeff_token
    _writeCoeffToken(bw, totalCoeff, trailingOnes, nC);

    // 2. trailing_ones_sign_flag (reverse frequency order)
    for (int i = 0; i < trailingOnes; i++) {
      bw.writeBit(_levelsScratch[i] < 0 ? 1 : 0);
    }

    // 3. Remaining non-zero levels (§9.2.2)
    int suffixLength = (totalCoeff > 10 && trailingOnes < 3) ? 1 : 0;
    for (int i = trailingOnes; i < totalCoeff; i++) {
      final int level = _levelsScratch[i];
      int levelCode = level > 0 ? ((level << 1) - 2) : ((-level << 1) - 1);
      if (i == trailingOnes && trailingOnes < 3) {
        levelCode -= 2;
      }

      if ((levelCode >> suffixLength) < 14) {
        final int prefix = levelCode >> suffixLength;
        bw.writeBits(1, prefix + 1); // prefix zeros followed by terminating 1
        if (suffixLength > 0) {
          bw.writeBits(levelCode & ((1 << suffixLength) - 1), suffixLength);
        }
      } else if (suffixLength == 0 && levelCode < 30) {
        bw.writeBits(1, 15); // level_prefix = 14 (14 zeros + 1)
        bw.writeBits(levelCode - 14, 4);
      } else if (suffixLength > 0 && (levelCode >> suffixLength) == 14) {
        bw.writeBits(1, 15); // level_prefix = 14
        bw.writeBits(levelCode - (14 << suffixLength), suffixLength);
      } else {
        final int baseOffset = suffixLength == 0 ? 30 : (15 << suffixLength);
        final int rem = levelCode - baseOffset;
        if (rem < 4096) {
          bw.writeBits(1, 16); // level_prefix = 15 (15 zeros + 1)
          bw.writeBits(rem, 12);
        } else {
          int prefixVal = 16;
          int extBits = 13;
          int adjusted = rem - 4096;
          while (adjusted >= (1 << extBits)) {
            adjusted -= (1 << extBits);
            prefixVal += 1;
            extBits += 1;
          }
          bw.writeBits(1, prefixVal + 1);
          bw.writeBits(adjusted, extBits);
        }
      }

      if (suffixLength == 0) {
        suffixLength = 1;
      }
      if (level.abs() > (3 << (suffixLength - 1)) && suffixLength < 6) {
        suffixLength += 1;
      }
    }

    // 4. total_zeros (§9.2.3)
    int zerosLeft = lastNzIdx + 1 - totalCoeff;
    if (totalCoeff < maxNumCoeff) {
      if (nC == -1) {
        final int entry = _totalZerosChromaDc[totalCoeff - 1][zerosLeft];
        bw.writeBits(entry & 0xFFFF, entry >> 16);
      } else {
        final int entry = _totalZeros4x4[totalCoeff - 1][zerosLeft];
        bw.writeBits(entry & 0xFFFF, entry >> 16);
      }
    }

    // 5. run_before (§9.2.4)
    for (int i = 0; i < totalCoeff - 1 && zerosLeft > 0; i++) {
      final int rb = _runsScratch[i];
      final int row = zerosLeft >= 7 ? 6 : (zerosLeft - 1);
      final int entry = _runBeforeTable[row][rb];
      bw.writeBits(entry & 0xFFFF, entry >> 16);
      zerosLeft -= rb;
    }

    return totalCoeff;
  }

  static void _writeCoeffToken(
    H264BitWriter bw,
    int totalCoeff,
    int trailingOnes,
    int nC,
  ) {
    if (nC == -1) {
      final int entry = _coeffTokenChromaDc[totalCoeff][trailingOnes];
      bw.writeBits(entry & 0xFFFF, entry >> 16);
      return;
    }
    if (nC >= 8) {
      if (totalCoeff == 0) {
        bw.writeBits(3, 6); // 000011
      } else {
        bw.writeBits(((totalCoeff - 1) << 2) | trailingOnes, 6);
      }
      return;
    }
    final int tableIdx = nC < 2 ? 0 : (nC < 4 ? 1 : 2);
    final int entry = _coeffTokenTables[tableIdx][totalCoeff][trailingOnes];
    bw.writeBits(entry & 0xFFFF, entry >> 16);
  }

  // Packed `(length << 16) | code` tables directly from ITU-T H.264 Tables 9-5, 9-7, 9-9, 9-10.
  static int _c(int len, int code) => (len << 16) | code;

  // Table 9-5(d): Chroma DC (maxNumCoeff = 4), indexed [TotalCoeff][TrailingOnes]
  static final List<List<int>> _coeffTokenChromaDc = <List<int>>[
    <int>[_c(2, 1)], // TC=0
    <int>[_c(6, 7), _c(1, 1)], // TC=1
    <int>[_c(6, 4), _c(6, 6), _c(3, 1)], // TC=2
    <int>[_c(6, 3), _c(7, 3), _c(7, 2), _c(6, 5)], // TC=3
    <int>[_c(6, 2), _c(8, 3), _c(8, 2), _c(7, 0)], // TC=4
  ];

  // Table 9-5(a)-(c): 4x4 Luma/Chroma AC (`nC < 2`, `2 <= nC < 4`, `4 <= nC < 8`)
  static final List<List<List<int>>> _coeffTokenTables = <List<List<int>>>[
    // nC in [0, 1]
    <List<int>>[
      <int>[_c(1, 1)], // TC=0
      <int>[_c(6, 5), _c(2, 1)], // TC=1
      <int>[_c(8, 7), _c(6, 4), _c(3, 1)], // TC=2
      <int>[_c(9, 7), _c(8, 6), _c(7, 5), _c(5, 3)], // TC=3
      <int>[_c(10, 7), _c(9, 6), _c(8, 5), _c(6, 3)], // TC=4
      <int>[_c(11, 7), _c(10, 6), _c(9, 5), _c(7, 4)], // TC=5
      <int>[_c(13, 15), _c(11, 6), _c(10, 5), _c(8, 4)], // TC=6
      <int>[_c(13, 11), _c(13, 14), _c(11, 5), _c(9, 4)], // TC=7
      <int>[_c(13, 8), _c(13, 10), _c(13, 13), _c(10, 4)], // TC=8
      <int>[_c(14, 15), _c(14, 14), _c(13, 9), _c(11, 4)], // TC=9
      <int>[_c(14, 11), _c(14, 10), _c(14, 13), _c(13, 12)], // TC=10
      <int>[_c(15, 15), _c(15, 14), _c(14, 9), _c(14, 12)], // TC=11
      <int>[_c(15, 11), _c(15, 10), _c(15, 13), _c(14, 8)], // TC=12
      <int>[_c(16, 15), _c(15, 1), _c(15, 9), _c(15, 12)], // TC=13
      <int>[_c(16, 11), _c(16, 14), _c(16, 13), _c(15, 8)], // TC=14
      <int>[_c(16, 7), _c(16, 10), _c(16, 9), _c(16, 12)], // TC=15
      <int>[_c(16, 4), _c(16, 6), _c(16, 5), _c(16, 8)], // TC=16
    ],
    // nC in [2, 3]
    <List<int>>[
      <int>[_c(2, 3)], // TC=0
      <int>[_c(6, 11), _c(2, 2)], // TC=1
      <int>[_c(6, 7), _c(5, 7), _c(3, 3)], // TC=2
      <int>[_c(7, 7), _c(6, 10), _c(6, 9), _c(4, 5)], // TC=3
      <int>[_c(8, 7), _c(6, 6), _c(6, 5), _c(4, 4)], // TC=4
      <int>[_c(8, 4), _c(7, 6), _c(7, 5), _c(5, 6)], // TC=5
      <int>[_c(9, 7), _c(8, 6), _c(8, 5), _c(6, 8)], // TC=6
      <int>[_c(11, 15), _c(9, 6), _c(9, 5), _c(6, 4)], // TC=7
      <int>[_c(11, 11), _c(11, 14), _c(11, 13), _c(7, 4)], // TC=8
      <int>[_c(12, 15), _c(11, 10), _c(11, 9), _c(9, 4)], // TC=9
      <int>[_c(12, 11), _c(12, 14), _c(12, 13), _c(11, 12)], // TC=10
      <int>[_c(12, 8), _c(12, 10), _c(12, 9), _c(11, 8)], // TC=11
      <int>[_c(13, 15), _c(13, 14), _c(13, 13), _c(12, 12)], // TC=12
      <int>[_c(13, 11), _c(13, 10), _c(13, 9), _c(13, 12)], // TC=13
      <int>[_c(13, 7), _c(14, 11), _c(13, 6), _c(13, 8)], // TC=14
      <int>[_c(14, 9), _c(14, 8), _c(14, 10), _c(13, 1)], // TC=15
      <int>[_c(14, 7), _c(14, 6), _c(14, 5), _c(14, 4)], // TC=16
    ],
    // nC in [4, 7]
    <List<int>>[
      <int>[_c(4, 15)], // TC=0
      <int>[_c(6, 15), _c(4, 14)], // TC=1
      <int>[_c(6, 11), _c(5, 15), _c(4, 13)], // TC=2
      <int>[_c(6, 8), _c(5, 12), _c(5, 14), _c(4, 12)], // TC=3
      <int>[_c(7, 15), _c(5, 10), _c(5, 11), _c(4, 11)], // TC=4
      <int>[_c(7, 11), _c(5, 8), _c(5, 9), _c(4, 10)], // TC=5
      <int>[_c(7, 9), _c(6, 14), _c(6, 13), _c(4, 9)], // TC=6
      <int>[_c(7, 8), _c(6, 10), _c(6, 9), _c(4, 8)], // TC=7
      <int>[_c(8, 15), _c(7, 14), _c(7, 13), _c(5, 13)], // TC=8
      <int>[_c(8, 11), _c(8, 14), _c(7, 10), _c(6, 12)], // TC=9
      <int>[_c(9, 15), _c(8, 10), _c(8, 13), _c(7, 12)], // TC=10
      <int>[_c(9, 11), _c(9, 14), _c(8, 9), _c(8, 12)], // TC=11
      <int>[_c(9, 8), _c(9, 10), _c(9, 13), _c(8, 8)], // TC=12
      <int>[_c(10, 13), _c(9, 7), _c(9, 9), _c(9, 12)], // TC=13
      <int>[_c(10, 9), _c(10, 12), _c(10, 11), _c(10, 10)], // TC=14
      <int>[_c(10, 5), _c(10, 8), _c(10, 7), _c(10, 6)], // TC=15
      <int>[_c(10, 1), _c(10, 4), _c(10, 3), _c(10, 2)], // TC=16
    ],
  ];

  // Table 9-9: total_zeros for Chroma DC (maxNumCoeff = 4), indexed [TotalCoeff - 1][total_zeros]
  static final List<List<int>> _totalZerosChromaDc = <List<int>>[
    <int>[_c(1, 1), _c(2, 1), _c(3, 1), _c(3, 0)], // TC=1
    <int>[_c(1, 1), _c(2, 1), _c(2, 0)], // TC=2
    <int>[_c(1, 1), _c(1, 0)], // TC=3
  ];

  // Table 9-7: total_zeros for 4x4 blocks (max 16), indexed [TotalCoeff - 1][total_zeros]
  static final List<List<int>> _totalZeros4x4 = <List<int>>[
    // TC=1 (tz 0..15)
    <int>[
      _c(1, 1), _c(3, 3), _c(3, 2), _c(4, 3),
      _c(4, 2), _c(5, 3), _c(5, 2), _c(6, 3),
      _c(6, 2), _c(7, 3), _c(7, 2), _c(8, 3),
      _c(8, 2), _c(9, 3), _c(9, 2), _c(9, 1),
    ],
    // TC=2 (tz 0..14)
    <int>[
      _c(3, 7), _c(3, 6), _c(3, 5), _c(3, 4),
      _c(3, 3), _c(4, 5), _c(4, 4), _c(4, 3),
      _c(4, 2), _c(5, 3), _c(5, 2), _c(6, 3),
      _c(6, 2), _c(6, 1), _c(6, 0),
    ],
    // TC=3 (tz 0..13)
    <int>[
      _c(4, 5), _c(3, 7), _c(3, 6), _c(3, 5),
      _c(4, 4), _c(4, 3), _c(3, 4), _c(3, 3),
      _c(4, 2), _c(5, 3), _c(5, 2), _c(6, 1),
      _c(5, 1), _c(6, 0),
    ],
    // TC=4 (tz 0..12)
    <int>[
      _c(5, 3), _c(3, 7), _c(4, 5), _c(4, 4),
      _c(3, 6), _c(3, 5), _c(3, 4), _c(4, 3),
      _c(3, 3), _c(4, 2), _c(5, 2), _c(5, 1),
      _c(5, 0),
    ],
    // TC=5 (tz 0..11)
    <int>[
      _c(4, 5), _c(4, 4), _c(4, 3), _c(3, 7),
      _c(3, 6), _c(3, 5), _c(3, 4), _c(3, 3),
      _c(4, 2), _c(5, 1), _c(4, 1), _c(5, 0),
    ],
    // TC=6 (tz 0..10)
    <int>[
      _c(6, 1), _c(5, 1), _c(3, 7), _c(3, 6),
      _c(3, 5), _c(3, 4), _c(3, 3), _c(3, 2),
      _c(4, 1), _c(3, 1), _c(6, 0),
    ],
    // TC=7 (tz 0..9)
    <int>[
      _c(6, 1), _c(5, 1), _c(3, 5), _c(3, 4),
      _c(3, 3), _c(2, 3), _c(3, 2), _c(4, 1),
      _c(3, 1), _c(6, 0),
    ],
    // TC=8 (tz 0..8)
    <int>[
      _c(6, 1), _c(4, 1), _c(5, 1), _c(3, 3),
      _c(2, 3), _c(2, 2), _c(3, 2), _c(3, 1),
      _c(6, 0),
    ],
    // TC=9 (tz 0..7)
    <int>[
      _c(6, 1), _c(6, 0), _c(4, 1), _c(2, 3),
      _c(2, 2), _c(3, 1), _c(2, 1), _c(5, 1),
    ],
    // TC=10 (tz 0..6)
    <int>[
      _c(5, 1), _c(5, 0), _c(3, 1), _c(2, 3),
      _c(2, 2), _c(2, 1), _c(4, 1),
    ],
    // TC=11 (tz 0..5)
    <int>[_c(4, 0), _c(4, 1), _c(3, 1), _c(3, 2), _c(1, 1), _c(3, 3)],
    // TC=12 (tz 0..4)
    <int>[_c(4, 0), _c(4, 1), _c(2, 1), _c(1, 1), _c(3, 1)],
    // TC=13 (tz 0..3)
    <int>[_c(3, 0), _c(3, 1), _c(1, 1), _c(2, 1)],
    // TC=14 (tz 0..2)
    <int>[_c(2, 0), _c(2, 1), _c(1, 1)],
    // TC=15 (tz 0..1)
    <int>[_c(1, 0), _c(1, 1)],
  ];

  // Table 9-10: run_before indexed [min(zerosLeft, 7) - 1][run_before]
  static final List<List<int>> _runBeforeTable = <List<int>>[
    <int>[_c(1, 1), _c(1, 0)], // zerosLeft = 1
    <int>[_c(1, 1), _c(2, 1), _c(2, 0)], // zerosLeft = 2
    <int>[_c(2, 3), _c(2, 2), _c(2, 1), _c(2, 0)], // zerosLeft = 3
    <int>[_c(2, 3), _c(2, 2), _c(2, 1), _c(3, 1), _c(3, 0)], // zerosLeft = 4
    <int>[_c(2, 3), _c(2, 2), _c(3, 3), _c(3, 2), _c(3, 1), _c(3, 0)], // zerosLeft = 5
    <int>[
      _c(2, 3), _c(3, 0), _c(3, 1), _c(3, 3), _c(3, 2), _c(3, 5), _c(3, 4),
    ], // zerosLeft = 6
    <int>[
      _c(3, 7), _c(3, 6), _c(3, 5), _c(3, 4),
      _c(3, 3), _c(3, 2), _c(3, 1), _c(4, 1),
      _c(5, 1), _c(6, 1), _c(7, 1), _c(8, 1),
      _c(9, 1), _c(10, 1), _c(11, 1),
    ], // zerosLeft >= 7
  ];
}
