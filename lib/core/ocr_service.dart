import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// OCR 100 % local, sans cloud ni clé :
/// Android → Google ML Kit (latin) · macOS → Apple Vision (canal natif) · Windows → Windows.Media.Ocr (WinRT via PowerShell).
class OcrService {
  static const _mac = MethodChannel('print_humanum/ocr');

  static Future<String> recognizeFile(String imagePath) async {
    if (Platform.isAndroid || Platform.isIOS) return _mlkit(imagePath);
    if (Platform.isMacOS) return (await _mac.invokeMethod<String>('recognize', {'path': imagePath})) ?? '';
    if (Platform.isWindows) return _windows(imagePath);
    throw UnsupportedError('OCR non disponible sur cette plateforme');
  }

  static Future<String> recognizeBytes(Uint8List bytes) async {
    final tmp = await getTemporaryDirectory();
    final f = File(p.join(tmp.path, 'ocr ${DateTime.now().microsecondsSinceEpoch}.png'));
    await f.writeAsBytes(bytes);
    try {
      return await recognizeFile(f.path);
    } finally {
      if (await f.exists()) await f.delete();
    }
  }

  static Future<String> _mlkit(String path) async {
    final rec = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final r = await rec.processImage(InputImage.fromFilePath(path));
      return r.blocks.map((b) => b.text).join('\n\n');
    } finally {
      await rec.close();
    }
  }

  static const _ps = r'''
param([string]$Path)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
Add-Type -AssemblyName System.Runtime.WindowsRuntime
$asTask = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' })[0]
function Await($op, [Type]$t) { $task = $asTask.MakeGenericMethod($t).Invoke($null, @($op)); $task.Wait(-1) | Out-Null; $task.Result }
[Windows.Storage.StorageFile, Windows.Storage, ContentType = WindowsRuntime] | Out-Null
[Windows.Media.Ocr.OcrEngine, Windows.Foundation, ContentType = WindowsRuntime] | Out-Null
[Windows.Graphics.Imaging.BitmapDecoder, Windows.Foundation, ContentType = WindowsRuntime] | Out-Null
$file = Await ([Windows.Storage.StorageFile]::GetFileFromPathAsync($Path)) ([Windows.Storage.StorageFile])
$stream = Await ($file.OpenAsync([Windows.Storage.FileAccessMode]::Read)) ([Windows.Storage.Streams.IRandomAccessStream])
$decoder = Await ([Windows.Graphics.Imaging.BitmapDecoder]::CreateAsync($stream)) ([Windows.Graphics.Imaging.BitmapDecoder])
$bitmap = Await ($decoder.GetSoftwareBitmapAsync()) ([Windows.Graphics.Imaging.SoftwareBitmap])
$lang = New-Object Windows.Globalization.Language 'fr-FR'
if ([Windows.Media.Ocr.OcrEngine]::IsLanguageSupported($lang)) { $engine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromLanguage($lang) } else { $engine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromUserProfileLanguages() }
if ($null -eq $engine) { throw 'Aucun moteur OCR Windows disponible (pack de langue manquant).' }
$result = Await ($engine.RecognizeAsync($bitmap)) ([Windows.Media.Ocr.OcrResult])
($result.Lines | ForEach-Object { $_.Text }) -join "`n"
''';

  static Future<String> _windows(String path) async {
    final tmp = await getTemporaryDirectory();
    final script = File(p.join(tmp.path, 'print-humanum-ocr.ps1'));
    await script.writeAsString('﻿$_ps', encoding: utf8);
    // Windows.Media.Ocr limite la taille d'image (OcrEngine.MaxImageDimension = 10000 px) : nos images sont ≤ 2600 px.
    final r = await Process.run(
      'powershell.exe',
      ['-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-File', script.path, '-Path', path],
      stdoutEncoding: utf8,
      stderrEncoding: utf8,
    );
    if (r.exitCode != 0) throw ProcessException('powershell', const [], (r.stderr as String).trim(), r.exitCode);
    return (r.stdout as String).trim();
  }
}
