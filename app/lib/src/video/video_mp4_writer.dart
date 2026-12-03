import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'video_file_sink_native.dart'
    if (dart.library.js_interop) 'video_file_sink_stub.dart' as platform_sink;

/// Lightweight summary returned by [`Mp4Inspector`] validating `ftyp`, `moov`,
/// `mdat`, sample count parity, and duration on exported MP4 streams.
class Mp4InspectionReport {
  const Mp4InspectionReport({
    required this.hasFtyp,
    required this.hasMoov,
    required this.hasMdat,
    required this.topLevelBoxTypes,
    required this.timescale,
    required this.durationUnits,
    required this.videoSampleCount,
    required this.hasAudioTrack,
    this.audioCodecTag,
    required this.totalBytes,
  });

  final bool hasFtyp;
  final bool hasMoov;
  final bool hasMdat;
  final List<String> topLevelBoxTypes;
  final int timescale;
  final int durationUnits;
  final int videoSampleCount;
  final bool hasAudioTrack;
  final String? audioCodecTag;
  final int totalBytes;

  bool get isValidContainer =>
      hasFtyp && hasMoov && hasMdat && videoSampleCount > 0 && durationUnits > 0;
}

/// Parses ISO/IEC 14496-12 MP4 atoms directly to verify structural container integrity.
abstract final class Mp4Inspector {
  /// Constant-memory (`O(moov)`) inspection from pre-walked top-level headers
  /// and compact `moov` body bytes (never holds `mdat` payload in RAM).
  static Mp4InspectionReport inspectSplitAtoms({
    required bool hasFtyp,
    required bool hasMoov,
    required bool hasMdat,
    required List<String> topLevelBoxTypes,
    required Uint8List? moovBodyBytes,
    required int totalBytes,
  }) {
    final _MoovScan scan = moovBodyBytes != null
        ? _scanMoov(moovBodyBytes, 0, moovBodyBytes.lengthInBytes)
        : const _MoovScan(
            timescale: 0,
            durationUnits: 0,
            videoSampleCount: 0,
            hasAudioTrack: false,
            audioCodecTag: null,
          );
    return Mp4InspectionReport(
      hasFtyp: hasFtyp,
      hasMoov: hasMoov,
      hasMdat: hasMdat,
      topLevelBoxTypes: topLevelBoxTypes,
      timescale: scan.timescale,
      durationUnits: scan.durationUnits,
      videoSampleCount: scan.videoSampleCount,
      hasAudioTrack: scan.hasAudioTrack,
      audioCodecTag: scan.audioCodecTag,
      totalBytes: totalBytes,
    );
  }

  static Mp4InspectionReport inspectBytes(Uint8List data) {
    final ByteData view = ByteData.sublistView(data);
    final List<String> topTypes = <String>[];
    bool hasFtyp = false;
    bool hasMoov = false;
    bool hasMdat = false;
    int timescale = 0;
    int durationUnits = 0;
    int videoSampleCount = 0;
    bool hasAudioTrack = false;
    String? audioCodecTag;

    int pos = 0;
    while (pos + 8 <= data.lengthInBytes) {
      int size = view.getUint32(pos, Endian.big);
      final String type = ascii.decode(
        data.sublist(pos + 4, pos + 8),
        allowInvalid: true,
      );
      int headerLen = 8;
      if (size == 1 && pos + 16 <= data.lengthInBytes) {
        size = view.getUint64(pos + 8, Endian.big);
        headerLen = 16;
      } else if (size == 0) {
        size = data.lengthInBytes - pos;
      }
      if (size < headerLen || pos + size > data.lengthInBytes) break;

      topTypes.add(type);
      if (type == 'ftyp') hasFtyp = true;
      if (type == 'moov') {
        hasMoov = true;
        final _MoovScan scan = _scanMoov(data, pos + headerLen, pos + size);
        timescale = scan.timescale;
        durationUnits = scan.durationUnits;
        videoSampleCount = scan.videoSampleCount;
        hasAudioTrack = scan.hasAudioTrack;
        audioCodecTag = scan.audioCodecTag;
      }
      if (type == 'mdat') hasMdat = true;
      pos += size;
    }

    return Mp4InspectionReport(
      hasFtyp: hasFtyp,
      hasMoov: hasMoov,
      hasMdat: hasMdat,
      topLevelBoxTypes: topTypes,
      timescale: timescale,
      durationUnits: durationUnits,
      videoSampleCount: videoSampleCount,
      hasAudioTrack: hasAudioTrack,
      audioCodecTag: audioCodecTag,
      totalBytes: data.lengthInBytes,
    );
  }

  static _MoovScan _scanMoov(Uint8List data, int start, int end) {
    final ByteData view = ByteData.sublistView(data);
    int timescale = 0;
    int durationUnits = 0;
    int videoSampleCount = 0;
    bool hasAudioTrack = false;
    bool inVideoTrak = false;
    bool inAudioTrak = false;
    String? audioCodecTag;

    void walk(int s, int e) {
      int p = s;
      while (p + 8 <= e) {
        int sz = view.getUint32(p, Endian.big);
        final String ty = ascii.decode(data.sublist(p + 4, p + 8), allowInvalid: true);
        if (sz < 8 || p + sz > e) break;
        final int body = p + 8;
        final int boxEnd = p + sz;
        if (ty == 'mvhd' && body + 20 <= boxEnd) {
          final int version = data[body];
          if (version == 0) {
            timescale = view.getUint32(body + 12, Endian.big);
            durationUnits = view.getUint32(body + 16, Endian.big);
          }
        } else if (ty == 'trak') {
          inVideoTrak = false;
          inAudioTrak = false;
          walk(body, boxEnd);
        } else if (ty == 'hdlr' && body + 12 <= boxEnd) {
          final String handler = ascii.decode(
            data.sublist(body + 8, body + 12),
            allowInvalid: true,
          );
          if (handler == 'vide') inVideoTrak = true;
          if (handler == 'soun') {
            hasAudioTrack = true;
            inAudioTrak = true;
          }
        } else if (ty == 'stsd' && body + 16 <= boxEnd) {
          if (inAudioTrak) {
            audioCodecTag = ascii.decode(
              data.sublist(body + 12, body + 16),
              allowInvalid: true,
            );
          }
        } else if (ty == 'stsz' && body + 12 <= boxEnd) {
          if (inVideoTrak) {
            videoSampleCount = view.getUint32(body + 8, Endian.big);
          }
        } else if (ty == 'mdia' || ty == 'minf' || ty == 'stbl') {
          walk(body, boxEnd);
        }
        p += sz;
      }
    }

    walk(start, end);
    return _MoovScan(
      timescale: timescale,
      durationUnits: durationUnits,
      videoSampleCount: videoSampleCount,
      hasAudioTrack: hasAudioTrack,
      audioCodecTag: audioCodecTag,
    );
  }
}

class _MoovScan {
  const _MoovScan({
    required this.timescale,
    required this.durationUnits,
    required this.videoSampleCount,
    required this.hasAudioTrack,
    required this.audioCodecTag,
  });

  final int timescale;
  final int durationUnits;
  final int videoSampleCount;
  final bool hasAudioTrack;
  final String? audioCodecTag;
}

class _BitWriter {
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

  void writeRawBytes(Uint8List bytes) {
    alignZero();
    _out.add(bytes);
  }

  Uint8List takeBytes() => _out.takeBytes();
}

/// Pure-Dart GPL-free ISO/IEC 14496-12 + Baseline `avc1` (`I_PCM` + `P_SKIP`)
/// + optional LPCM (`sowt`) streaming MP4 muxer with bounded single-frame RAM.
class IsoBmffMp4StreamingMuxer {
  IsoBmffMp4StreamingMuxer({
    required this.width,
    required this.height,
    required this.fps,
    required this.sink,
    this.audioSampleRateHz = 44100,
    this.includeAudioTrack = false,
  })  : _mbWidth = (width + 15) ~/ 16,
        _mbHeight = (height + 15) ~/ 16,
        _sps = _buildSps(width, height),
        _pps = _buildPps();

  final int width;
  final int height;
  final int fps;
  final int audioSampleRateHz;
  final bool includeAudioTrack;
  final platform_sink.PlatformVideoFileSink sink;

  final int _mbWidth;
  final int _mbHeight;
  final Uint8List _sps;
  final Uint8List _pps;

  int _mdatHeaderOffset = 0;
  bool _headerWritten = false;
  int _videoSampleIdx = 0;
  int _idrCount = 0;
  final List<int> _videoSampleSizes = <int>[];
  final List<int> _videoChunkOffsets = <int>[];
  final List<int> _syncSamples = <int>[];

  Uint8List? _reusableMacroblockYuv;
  final List<Uint8List?> _cachedPSkipSamples = List<Uint8List?>.filled(16, null);

  int? _audioChunkOffset;
  int _audioSampleCount = 0;

  static const int _maxUint32Mp4Limit = 0xFFFFFFFF;

  void _ensureWithinUint32Limit(int additionalBytes) {
    if (sink.bytesWritten + additionalBytes > _maxUint32Mp4Limit) {
      throw StateError(
        'MP4 stream exceeds 32-bit ISO-BMFF stco/mdat 4 GiB offset ceiling.',
      );
    }
  }

  static Uint8List _buildSps(int w, int h) {
    final int mbW = (w + 15) ~/ 16;
    final int mbH = (h + 15) ~/ 16;
    final int cropRight = (mbW * 16 - w) ~/ 2;
    final int cropBottom = (mbH * 16 - h) ~/ 2;
    final bool hasCrop = cropRight > 0 || cropBottom > 0;

    final _BitWriter bw = _BitWriter();
    bw.writeBits(0x67, 8); // nal_ref_idc=3, nal_unit_type=7 (SPS)
    bw.writeBits(66, 8); // Baseline profile
    bw.writeBits(0xC0, 8); // constraint_set0_flag=1, constraint_set1_flag=1
    bw.writeBits(40, 8); // Level 4.0
    bw.writeUe(0); // seq_parameter_set_id
    bw.writeUe(0); // log2_max_frame_num_minus4 = 0 (4-bit frame_num)
    bw.writeUe(2); // pic_order_cnt_type = 2
    bw.writeUe(1); // max_num_ref_frames = 1
    bw.writeBit(0); // gaps_in_frame_num_value_allowed_flag
    bw.writeUe(mbW - 1);
    bw.writeUe(mbH - 1);
    bw.writeBit(1); // frame_mbs_only_flag = 1
    bw.writeBit(0); // direct_8x8_inference_flag = 0
    bw.writeBit(hasCrop ? 1 : 0);
    if (hasCrop) {
      bw.writeUe(0); // left
      bw.writeUe(cropRight);
      bw.writeUe(0); // top
      bw.writeUe(cropBottom);
    }
    bw.writeBit(0); // vui_parameters_present_flag = 0
    bw.writeRbspTrailingBits();
    return bw.takeBytes();
  }

  static Uint8List _buildPps() {
    final _BitWriter bw = _BitWriter();
    bw.writeBits(0x68, 8); // nal_ref_idc=3, nal_unit_type=8 (PPS)
    bw.writeUe(0); // pic_parameter_set_id
    bw.writeUe(0); // seq_parameter_set_id
    bw.writeBit(0); // entropy_coding_mode_flag (CAVLC)
    bw.writeBit(0); // bottom_field_pic_order_in_frame_present_flag
    bw.writeUe(0); // num_slice_groups_minus1
    bw.writeUe(0); // num_ref_idx_l0_default_active_minus1
    bw.writeUe(0); // num_ref_idx_l1_default_active_minus1
    bw.writeBit(0); // weighted_pred_flag
    bw.writeBits(0, 2); // weighted_bipred_idc
    bw.writeSe(0); // pic_init_qp_minus26
    bw.writeSe(0); // pic_init_qs_minus26
    bw.writeSe(0); // chroma_qp_index_offset
    bw.writeBit(0); // deblocking_filter_control_present_flag
    bw.writeBit(0); // constrained_intra_pred_flag
    bw.writeBit(0); // redundant_pic_cnt_present_flag
    bw.writeRbspTrailingBits();
    return bw.takeBytes();
  }

  Future<void> _ensureContainerHeader() async {
    if (_headerWritten) return;
    _headerWritten = true;
    final Uint8List ftyp = _box(
      'ftyp',
      _concat(<Uint8List>[
        _ascii('isom'),
        _u32(512),
        _ascii('isom'),
        _ascii('iso2'),
        _ascii('avc1'),
        _ascii('mp41'),
      ]),
    );
    await sink.writeBytes(ftyp);
    _mdatHeaderOffset = sink.bytesWritten;
    await sink.writeBytes(_concat(<Uint8List>[_u32(8), _ascii('mdat')]));
  }

  /// Writes the keyframe for a ply transition (BT.601 studio-range I_PCM `avc1`),
  /// then streams lightweight `P_SKIP` reference hold frames for repeated duration frames.
  Future<void> writePlyFrameGroup({
    required Uint8List rgbaBytes,
    required int repeatFrameCount,
  }) async {
    await _ensureContainerHeader();
    final int totalFramesInGroup = math.max(1, repeatFrameCount);

    // 1. Write keyframe (IDR I_PCM, frame_num = 0)
    final Uint8List idrSample = _encodeAvccIdrIpcmSample(rgbaBytes);
    _ensureWithinUint32Limit(idrSample.lengthInBytes);
    final int keyOffset = sink.bytesWritten;
    await sink.writeBytes(idrSample);
    _videoSampleIdx += 1;
    _videoSampleSizes.add(idrSample.lengthInBytes);
    _videoChunkOffsets.add(keyOffset);
    _syncSamples.add(_videoSampleIdx);

    // 2. Write remaining static hold frames as compliant Baseline P_SKIP reference slices
    // (`nal_ref_idc = 2`, advancing `frame_num` mod 16 for H.264 §7.4.3 POC type 2).
    for (int f = 1; f < totalFramesInGroup; f++) {
      final Uint8List skipSample = _encodeAvccPSkipSample(f & 0xF);
      _ensureWithinUint32Limit(skipSample.lengthInBytes);
      final int off = sink.bytesWritten;
      await sink.writeBytes(skipSample);
      _videoSampleIdx += 1;
      _videoSampleSizes.add(skipSample.lengthInBytes);
      _videoChunkOffsets.add(off);
    }
  }

  /// Writes pre-rendered audio track (little-endian 16-bit PCM matching `sowt`)
  /// directly into `mdat`.
  Future<void> writeLittleEndianPcmAudio(Uint8List pcmBytes) async {
    if (!includeAudioTrack || pcmBytes.isEmpty) return;
    await _ensureContainerHeader();
    _ensureWithinUint32Limit(pcmBytes.lengthInBytes);
    _audioChunkOffset = sink.bytesWritten;
    _audioSampleCount = pcmBytes.lengthInBytes ~/ 2;
    await sink.writeBytes(pcmBytes);
  }

  Future<Uint8List?> finalize() async {
    await _ensureContainerHeader();
    final int mdatSize = sink.bytesWritten - _mdatHeaderOffset;
    if (mdatSize > _maxUint32Mp4Limit) {
      throw StateError(
        'MP4 mdat box exceeds 32-bit ISO-BMFF 4 GiB limit ($mdatSize bytes).',
      );
    }
    await sink.patchUint32BeAt(_mdatHeaderOffset, mdatSize);

    final Uint8List moov = _buildMoovBox();
    await sink.writeBytes(moov);
    return sink.commit();
  }

  Uint8List _encodeAvccIdrIpcmSample(Uint8List rgba) {
    final _BitWriter bw = _BitWriter();
    bw.writeBits(0x65, 8); // nal_ref_idc=3, nal_unit_type=5 (IDR)
    bw.writeUe(0); // first_mb_in_slice = 0
    bw.writeUe(7); // slice_type = 7 (all I)
    bw.writeUe(0); // pic_parameter_set_id = 0
    bw.writeBits(0, 4); // frame_num = 0
    bw.writeUe(_idrCount);
    _idrCount += 1;
    bw.writeBit(0); // no_output_of_prior_pics_flag
    bw.writeBit(0); // long_term_reference_flag
    bw.writeSe(0); // slice_qp_delta = 0

    final Uint8List mbBuf = _reusableMacroblockYuv ??= Uint8List(384);
    for (int mbY = 0; mbY < _mbHeight; mbY++) {
      for (int mbX = 0; mbX < _mbWidth; mbX++) {
        bw.writeUe(25); // I_PCM
        bw.alignZero(); // pcm_alignment_zero_bit
        _fillStudioYuv420Macroblock(rgba, mbX, mbY, mbBuf);
        bw.writeRawBytes(mbBuf);
      }
    }
    bw.writeRbspTrailingBits();
    final Uint8List nalu = bw.takeBytes();
    return _wrapAvccSample(nalu);
  }

  Uint8List _encodeAvccPSkipSample(int frameNumMod16) {
    final int slot = frameNumMod16 & 0xF;
    final Uint8List? cached = _cachedPSkipSamples[slot];
    if (cached != null) {
      return cached;
    }
    final _BitWriter bw = _BitWriter();
    bw.writeBits(0x41, 8); // nal_ref_idc=2, nal_unit_type=1 (reference P slice)
    bw.writeUe(0); // first_mb_in_slice = 0
    bw.writeUe(5); // slice_type = 5 (all P)
    bw.writeUe(0); // pic_parameter_set_id = 0
    bw.writeBits(slot, 4);
    bw.writeBit(0); // num_ref_idx_active_override_flag
    bw.writeBit(0); // ref_pic_list_modification_flag_l0
    bw.writeBit(0); // dec_ref_pic_marking: adaptive_ref_pic_marking_mode_flag = 0
    bw.writeSe(0); // slice_qp_delta
    bw.writeUe(_mbWidth * _mbHeight); // mb_skip_run = all MBs
    bw.writeRbspTrailingBits();
    final Uint8List sample = _wrapAvccSample(bw.takeBytes());
    _cachedPSkipSamples[slot] = sample;
    return sample;
  }

  /// Converts a 16x16 RGBA region into studio-range BT.601 YUV420 (`16..240`).
  /// Because all output bytes are `>= 16`, raw bytes never emulate `0x000001`.
  void _fillStudioYuv420Macroblock(
    Uint8List rgba,
    int mbX,
    int mbY,
    Uint8List dst,
  ) {
    final int baseX = mbX * 16;
    final int baseY = mbY * 16;

    // 256 Luma bytes
    int yIdx = 0;
    for (int row = 0; row < 16; row++) {
      final int py = math.min(height - 1, baseY + row);
      for (int col = 0; col < 16; col++) {
        final int px = math.min(width - 1, baseX + col);
        final int p = (py * width + px) * 4;
        final int r = rgba[p];
        final int g = rgba[p + 1];
        final int b = rgba[p + 2];
        final int y = ((66 * r + 129 * g + 25 * b + 128) >> 8) + 16;
        dst[yIdx++] = y.clamp(16, 235);
      }
    }

    // 64 Cb + 64 Cr bytes (2x2 subsampled)
    int cbIdx = 256;
    int crIdx = 320;
    for (int row = 0; row < 16; row += 2) {
      final int py = math.min(height - 1, baseY + row);
      for (int col = 0; col < 16; col += 2) {
        final int px = math.min(width - 1, baseX + col);
        final int p = (py * width + px) * 4;
        final int r = rgba[p];
        final int g = rgba[p + 1];
        final int b = rgba[p + 2];
        final int cb = ((-38 * r - 74 * g + 112 * b + 128) >> 8) + 128;
        final int cr = ((112 * r - 94 * g - 18 * b + 128) >> 8) + 128;
        dst[cbIdx++] = cb.clamp(16, 240);
        dst[crIdx++] = cr.clamp(16, 240);
      }
    }
  }

  Uint8List _wrapAvccSample(Uint8List nalu) =>
      _concat(<Uint8List>[_u32(nalu.lengthInBytes), nalu]);

  Uint8List _buildMoovBox() {
    final int totalFrames = _videoSampleSizes.length;
    final int nextTrackId = (includeAudioTrack && _audioSampleCount > 0) ? 3 : 2;
    final Uint8List mvhd = _box(
      'mvhd',
      _concat(<Uint8List>[
        _u32(0), // version+flags
        _u32(0), // creation
        _u32(0), // mod
        _u32(fps),
        _u32(totalFrames),
        _u32(0x00010000), // rate 1.0
        _u16(0x0100), // volume 1.0
        _zeros(10),
        _identityMatrix(),
        _zeros(24),
        _u32(nextTrackId),
      ]),
    );

    final Uint8List videoTrak = _buildVideoTrak(totalFrames);
    final List<Uint8List> children = <Uint8List>[mvhd, videoTrak];
    if (nextTrackId == 3 && _audioChunkOffset != null) {
      children.add(_buildAudioTrak());
    }
    return _box('moov', _concat(children));
  }

  Uint8List _buildVideoTrak(int totalFrames) {
    final Uint8List tkhd = _box(
      'tkhd',
      _concat(<Uint8List>[
        _u32(0x00000007), // enabled + in_movie + in_preview
        _u32(0),
        _u32(0),
        _u32(1), // track_id
        _u32(0),
        _u32(totalFrames),
        _zeros(8),
        _u16(0),
        _u16(0),
        _u16(0),
        _u16(0),
        _identityMatrix(),
        _u32(width << 16),
        _u32(height << 16),
      ]),
    );

    final Uint8List mdhd = _box(
      'mdhd',
      _concat(<Uint8List>[
        _u32(0),
        _u32(0),
        _u32(0),
        _u32(fps),
        _u32(totalFrames),
        _u16(0x55C4), // 'und'
        _u16(0),
      ]),
    );

    final Uint8List hdlr = _box(
      'hdlr',
      _concat(<Uint8List>[
        _u32(0),
        _u32(0),
        _ascii('vide'),
        _zeros(12),
        Uint8List.fromList(<int>[...ascii.encode('VideoHandler'), 0]),
      ]),
    );

    final Uint8List avcc = _box(
      'avcC',
      _concat(<Uint8List>[
        Uint8List.fromList(<int>[
          1,
          _sps[1],
          _sps[2],
          _sps[3],
          0xFF, // 4-byte NALU lengths
          0xE1, // 1 SPS
        ]),
        _u16(_sps.lengthInBytes),
        _sps,
        Uint8List.fromList(<int>[1]), // 1 PPS
        _u16(_pps.lengthInBytes),
        _pps,
      ]),
    );

    final Uint8List avc1 = _box(
      'avc1',
      _concat(<Uint8List>[
        _zeros(6),
        _u16(1), // data_reference_index
        _zeros(16),
        _u16(width),
        _u16(height),
        _u32(0x00480000), // 72 dpi
        _u32(0x00480000),
        _u32(0),
        _u16(1),
        _zeros(32), // compressor name
        _u16(0x0018), // depth 24
        _u16(0xFFFF),
        avcc,
      ]),
    );

    final Uint8List stsd = _box(
      'stsd',
      _concat(<Uint8List>[_u32(0), _u32(1), avc1]),
    );
    final Uint8List stts = _box(
      'stts',
      _concat(<Uint8List>[
        _u32(0),
        _u32(1),
        _u32(totalFrames),
        _u32(1),
      ]),
    );
    final Uint8List stss = _box(
      'stss',
      _concat(<Uint8List>[
        _u32(0),
        _u32(_syncSamples.length),
        for (final int s in _syncSamples) _u32(s),
      ]),
    );
    final Uint8List stsc = _box(
      'stsc',
      _concat(<Uint8List>[
        _u32(0),
        _u32(1),
        _u32(1),
        _u32(1),
        _u32(1),
      ]),
    );
    final Uint8List stsz = _box(
      'stsz',
      _concat(<Uint8List>[
        _u32(0),
        _u32(0),
        _u32(_videoSampleSizes.length),
        for (final int sz in _videoSampleSizes) _u32(sz),
      ]),
    );
    final Uint8List stco = _box(
      'stco',
      _concat(<Uint8List>[
        _u32(0),
        _u32(_videoChunkOffsets.length),
        for (final int off in _videoChunkOffsets) _u32(off),
      ]),
    );

    final Uint8List stbl =
        _box('stbl', _concat(<Uint8List>[stsd, stts, stss, stsc, stsz, stco]));
    final Uint8List vmhd = _box('vmhd', _concat(<Uint8List>[_u32(1), _zeros(8)]));
    final Uint8List minf =
        _box('minf', _concat(<Uint8List>[vmhd, _dinfBox(), stbl]));
    final Uint8List mdia =
        _box('mdia', _concat(<Uint8List>[mdhd, hdlr, minf]));
    return _box('trak', _concat(<Uint8List>[tkhd, mdia]));
  }

  Uint8List _buildAudioTrak() {
    final int durationInMovieScale =
        ((_audioSampleCount * fps) / audioSampleRateHz).round().clamp(1, 0x7FFFFFFF);
    final Uint8List tkhd = _box(
      'tkhd',
      _concat(<Uint8List>[
        _u32(0x00000007),
        _u32(0),
        _u32(0),
        _u32(2), // track_id
        _u32(0),
        _u32(durationInMovieScale),
        _zeros(8),
        _u16(0),
        _u16(0),
        _u16(0x0100), // volume 1.0
        _u16(0),
        _identityMatrix(),
        _u32(0),
        _u32(0),
      ]),
    );
    final Uint8List mdhd = _box(
      'mdhd',
      _concat(<Uint8List>[
        _u32(0),
        _u32(0),
        _u32(0),
        _u32(audioSampleRateHz),
        _u32(_audioSampleCount),
        _u16(0x55C4),
        _u16(0),
      ]),
    );
    final Uint8List hdlr = _box(
      'hdlr',
      _concat(<Uint8List>[
        _u32(0),
        _u32(0),
        _ascii('soun'),
        _zeros(12),
        Uint8List.fromList(<int>[...ascii.encode('SoundHandler'), 0]),
      ]),
    );
    final Uint8List sowt = _box(
      'sowt',
      _concat(<Uint8List>[
        _zeros(6),
        _u16(1),
        _zeros(8),
        _u16(1), // 1 channel
        _u16(16), // 16-bit
        _u16(0),
        _u16(0),
        _u32(audioSampleRateHz << 16),
      ]),
    );
    final Uint8List stsd = _box(
      'stsd',
      _concat(<Uint8List>[_u32(0), _u32(1), sowt]),
    );
    final Uint8List stts = _box(
      'stts',
      _concat(<Uint8List>[
        _u32(0),
        _u32(1),
        _u32(_audioSampleCount),
        _u32(1),
      ]),
    );
    final Uint8List stsc = _box(
      'stsc',
      _concat(<Uint8List>[
        _u32(0),
        _u32(1),
        _u32(1),
        _u32(_audioSampleCount),
        _u32(1),
      ]),
    );
    final Uint8List stsz = _box(
      'stsz',
      _concat(<Uint8List>[_u32(0), _u32(2), _u32(_audioSampleCount)]),
    );
    final Uint8List stco = _box(
      'stco',
      _concat(<Uint8List>[_u32(0), _u32(1), _u32(_audioChunkOffset ?? 0)]),
    );
    final Uint8List stbl =
        _box('stbl', _concat(<Uint8List>[stsd, stts, stsc, stsz, stco]));
    final Uint8List smhd = _box('smhd', _zeros(8));
    final Uint8List minf =
        _box('minf', _concat(<Uint8List>[smhd, _dinfBox(), stbl]));
    final Uint8List mdia =
        _box('mdia', _concat(<Uint8List>[mdhd, hdlr, minf]));
    return _box('trak', _concat(<Uint8List>[tkhd, mdia]));
  }

  Uint8List _dinfBox() {
    final Uint8List url = _box('url ', _u32(1));
    final Uint8List dref = _box('dref', _concat(<Uint8List>[_u32(0), _u32(1), url]));
    return _box('dinf', dref);
  }

  static Uint8List _box(String type, Uint8List payload) => _concat(<Uint8List>[
        _u32(8 + payload.lengthInBytes),
        _ascii(type),
        payload,
      ]);

  static Uint8List _ascii(String s) => Uint8List.fromList(ascii.encode(s));

  static Uint8List _u32(int v) {
    final ByteData bd = ByteData(4)..setUint32(0, v & 0xFFFFFFFF, Endian.big);
    return bd.buffer.asUint8List();
  }

  static Uint8List _u16(int v) {
    final ByteData bd = ByteData(2)..setUint16(0, v & 0xFFFF, Endian.big);
    return bd.buffer.asUint8List();
  }

  static Uint8List _zeros(int count) => Uint8List(count);

  static Uint8List _identityMatrix() => _concat(<Uint8List>[
        _u32(0x00010000),
        _zeros(12),
        _u32(0x00010000),
        _zeros(12),
        _u32(0x40000000),
      ]);

  static Uint8List _concat(List<Uint8List> parts) {
    final BytesBuilder b = BytesBuilder(copy: false);
    for (final Uint8List p in parts) {
      b.add(p);
    }
    return b.takeBytes();
  }
}
