import 'dart:async';

import 'certificate_exporter_native.dart'
    if (dart.library.js_interop) 'certificate_exporter_web.dart' as platform;
import 'curriculum_models.dart';

String _escapeHtml(String raw) => raw
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&#39;');

/// Builds a print-ready standalone HTML wrapper embedding the Rust-generated vector SVG certificate.
String buildPrintableCertificateHtml(MasteryCertificateDto cert) {
  final String safeTitle = _escapeHtml(cert.tierTitle);
  final String safeCertId = _escapeHtml(cert.certificateId);
  final String safeDigest = _escapeHtml(cert.verificationDigest);
  return '''<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>$safeTitle — $safeCertId</title>
  <style>
    @page { size: landscape; margin: 12mm; }
    body {
      margin: 0;
      padding: 24px;
      background: #0f172a;
      color: #f8fafc;
      font-family: system-ui, -apple-system, sans-serif;
      display: flex;
      flex-direction: column;
      align-items: center;
      gap: 16px;
    }
    .toolbar {
      display: flex;
      gap: 12px;
      align-items: center;
    }
    .print-btn {
      padding: 10px 18px;
      border-radius: 8px;
      border: none;
      background: #d4a64a;
      color: #0f172a;
      font-weight: 700;
      cursor: pointer;
    }
    .sheet {
      width: min(960px, 100%);
      box-shadow: 0 18px 48px rgba(0, 0, 0, 0.45);
      background: #faf6ec;
      border-radius: 12px;
      overflow: hidden;
    }
    .sheet svg {
      display: block;
      width: 100%;
      height: auto;
    }
    @media print {
      body { background: #ffffff; padding: 0; }
      .toolbar { display: none; }
      .sheet { box-shadow: none; width: 100%; }
    }
  </style>
</head>
<body>
  <div class="toolbar">
    <button class="print-btn" onclick="window.print()">Print / Save as PDF</button>
    <span>Certificate $safeCertId · Digest $safeDigest</span>
  </div>
  <div class="sheet">${cert.certificateSvg}</div>
</body>
</html>
''';
}

/// Saves or downloads a sanitized certificate artifact (`"svg"` or `"html"`) and returns a status message.
Future<String> exportCertificateArtifact(
  MasteryCertificateDto cert, {
  required String format,
  String? customDirectory,
}) {
  final String safeId = cert.certificateId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
  if (format == 'html') {
    return platform.saveOrDownloadTextArtifact(
      fileName: '$safeId.html',
      mimeType: 'text/html;charset=utf-8',
      contents: buildPrintableCertificateHtml(cert),
      customDirectory: customDirectory,
    );
  }
  return platform.saveOrDownloadTextArtifact(
    fileName: '$safeId.svg',
    mimeType: 'image/svg+xml;charset=utf-8',
    contents: cert.certificateSvg,
    customDirectory: customDirectory,
  );
}
