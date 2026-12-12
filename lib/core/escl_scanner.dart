import 'dart:async';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:multicast_dns/multicast_dns.dart';
import 'package:xml/xml.dart';

/// Scanner réseau eSCL / AirScan (Mopria Scan) : HP, Canon, Epson, Brother, Xerox, Kyocera…
/// Fonctionne sans pilote sur Android, Windows et macOS.
class EsclScanner {
  EsclScanner({required this.name, required this.host, this.port = 80, this.root = 'eSCL', this.tls = false});

  final String name;
  final String host;
  final int port;
  final String root;
  final bool tls;

  Uri _u(String path) => Uri(scheme: tls ? 'https' : 'http', host: host, port: port, path: '/$root/$path'.replaceAll('//', '/'));

  @override
  String toString() => '$name ($host)';

  /// Découverte mDNS des services _uscan._tcp (et _uscans._tcp en TLS).
  static Future<List<EsclScanner>> discover({Duration timeout = const Duration(seconds: 4)}) async {
    final found = <String, EsclScanner>{};
    final client = MDnsClient();
    try {
      await client.start();
      for (final svc in const ['_uscan._tcp.local', '_uscans._tcp.local']) {
        final tls = svc.startsWith('_uscans');
        await for (final ptr in client.lookup<PtrResourceRecord>(ResourceRecordQuery.serverPointer(svc), timeout: timeout)) {
          var root = 'eSCL';
          var label = ptr.domainName.split('._').first;
          await for (final txt in client.lookup<TxtResourceRecord>(ResourceRecordQuery.text(ptr.domainName), timeout: timeout)) {
            for (final kv in txt.text.split('\n')) {
              if (kv.startsWith('rs=')) root = kv.substring(3);
              if (kv.startsWith('ty=')) label = kv.substring(3);
            }
          }
          await for (final srv in client.lookup<SrvResourceRecord>(ResourceRecordQuery.service(ptr.domainName), timeout: timeout)) {
            await for (final ip in client.lookup<IPAddressResourceRecord>(ResourceRecordQuery.addressIPv4(srv.target), timeout: timeout)) {
              final h = ip.address.address;
              found.putIfAbsent('$h:${srv.port}', () => EsclScanner(name: label, host: h, port: srv.port, root: root, tls: tls));
            }
          }
        }
      }
    } catch (_) {
      // Multicast bloqué (réseau d'entreprise, Wi-Fi invité) : saisie manuelle de l'IP proposée dans l'UI.
    } finally {
      client.stop();
    }
    return found.values.toList();
  }

  /// Vérifie l'accessibilité et renvoie les sources disponibles (Vitre / Chargeur).
  Future<ScannerCaps> capabilities() async {
    final r = await http.get(_u('ScannerCapabilities')).timeout(const Duration(seconds: 6));
    if (r.statusCode != 200) throw StateError('Scanner injoignable (${r.statusCode})');
    final x = XmlDocument.parse(r.body);
    bool has(String local) => x.descendants.whereType<XmlElement>().any((e) => e.name.local == local);
    String? model;
    for (final e in x.descendants.whereType<XmlElement>()) {
      if (e.name.local == 'MakeAndModel') {
        model = e.innerText;
        break;
      }
    }
    return ScannerCaps(model: model ?? name, platen: has('Platen'), adf: has('Adf'));
  }

  String _settings({required String source, required String color, required int dpi}) => '''<?xml version="1.0" encoding="UTF-8"?>
<scan:ScanSettings xmlns:scan="http://schemas.hp.com/imaging/escl/2011/05/03" xmlns:pwg="http://www.pwg.org/schemas/2010/12/sm">
  <pwg:Version>2.0</pwg:Version>
  <pwg:ScanRegions>
    <pwg:ScanRegion>
      <pwg:Height>3508</pwg:Height>
      <pwg:Width>2480</pwg:Width>
      <pwg:XOffset>0</pwg:XOffset>
      <pwg:YOffset>0</pwg:YOffset>
      <pwg:ContentRegionUnits>escl:ThreeHundredthsOfInches</pwg:ContentRegionUnits>
    </pwg:ScanRegion>
  </pwg:ScanRegions>
  <pwg:InputSource>$source</pwg:InputSource>
  <scan:ColorMode>$color</scan:ColorMode>
  <scan:XResolution>$dpi</scan:XResolution>
  <scan:YResolution>$dpi</scan:YResolution>
  <pwg:DocumentFormat>image/jpeg</pwg:DocumentFormat>
  <scan:DocumentFormatExt>image/jpeg</scan:DocumentFormatExt>
</scan:ScanSettings>''';

  /// Lance un travail de numérisation et récupère toutes les pages (vitre = 1 page, chargeur = n pages).
  Future<List<Uint8List>> scan({bool adf = false, bool color = true, int dpi = 300}) async {
    final res = await http
        .post(_u('ScanJobs'),
            headers: {'Content-Type': 'text/xml'},
            body: _settings(source: adf ? 'Feeder' : 'Platen', color: color ? 'RGB24' : 'Grayscale8', dpi: dpi))
        .timeout(const Duration(seconds: 15));
    if (res.statusCode != 201) throw StateError('Le scanner a refusé la demande (${res.statusCode})');
    final loc = res.headers['location'];
    if (loc == null) throw StateError('Réponse eSCL invalide (Location absent)');
    final job = Uri.parse(loc).hasScheme ? Uri.parse(loc) : _u('').resolve(loc);
    final next = job.replace(path: '${job.path.replaceAll(RegExp(r'/$'), '')}/NextDocument');

    final pages = <Uint8List>[];
    var retries = 0;
    while (true) {
      final r = await http.get(next).timeout(const Duration(seconds: 120));
      if (r.statusCode == 200) {
        pages.add(r.bodyBytes);
        retries = 0;
        if (!adf) break;
      } else if (r.statusCode == 503 && retries < 30) {
        retries++;
        await Future<void>.delayed(const Duration(milliseconds: 800));
      } else {
        break; // 404 = plus de page
      }
    }
    if (pages.isEmpty) throw StateError('Aucune page reçue. Vérifiez la vitre ou le chargeur.');
    return pages;
  }
}

class ScannerCaps {
  const ScannerCaps({required this.model, required this.platen, required this.adf});
  final String model;
  final bool platen;
  final bool adf;
}
