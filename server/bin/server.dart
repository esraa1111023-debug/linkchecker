// Link checker test server.
//
//   dart run bin/server.dart            (listens on 0.0.0.0:8080)
//   PORT=9000 dart run bin/server.dart
//
// GET /                         small web page to try links in a browser
// GET /api/check?url=...&lang=  JSON scan result (lang = en | ar)
// GET /health                   feed status
//
// No AI model and no API keys: redirects are followed here, the chain is
// checked against the free OpenPhish feed, and the offline rules decide.
import 'dart:convert';
import 'dart:io';

import 'package:linkcheck_core/linkcheck_core.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as io;

Future<void> main() async {
  final port = int.tryParse(Platform.environment['PORT'] ?? '') ?? 8080;
  final scanner = LinkScanner();
  final server = await io.serve(
    buildHandler(scanner),
    InternetAddress.anyIPv4,
    port,
  );
  stdout.writeln('Link checker server on http://0.0.0.0:${server.port}');
  for (final ip in await _lanAddresses()) {
    stdout.writeln('  phone on the same Wi-Fi: http://$ip:${server.port}');
  }
  // Warm the phishing feed so the first scan is fast.
  scanner.feed.refresh().then((_) =>
      stdout.writeln('OpenPhish feed: ${scanner.feed.size} URLs loaded'));
}

Handler buildHandler(LinkScanner scanner) {
  return const Pipeline()
      .addMiddleware(logRequests())
      .addMiddleware(_cors)
      .addHandler((Request req) async {
    switch (req.url.path) {
      case '':
        return Response.ok(_page,
            headers: {'content-type': 'text/html; charset=utf-8'});
      case 'health':
        return _json({
          'ok': true,
          'feedUrls': scanner.feed.size,
          'feedLoadedAt': scanner.feed.loadedAt?.toIso8601String(),
        });
      case 'api/check':
        final url = req.url.queryParameters['url']?.trim() ?? '';
        final lang = req.url.queryParameters['lang'] == 'ar' ? 'ar' : 'en';
        if (url.isEmpty) {
          return _json({'error': 'missing ?url='}, status: 400);
        }
        try {
          final result = await scanner.scan(url, languageCode: lang);
          return _json(result.toJson());
        } on FormatException catch (e) {
          return _json({'error': e.message}, status: 400);
        } catch (e) {
          return _json({'error': 'could not reach the link: $e'}, status: 502);
        }
      default:
        return Response.notFound('not found');
    }
  });
}

Response _json(Object body, {int status = 200}) => Response(
      status,
      body: jsonEncode(body),
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

Middleware get _cors => (inner) => (req) async {
      final res = req.method == 'OPTIONS' ? Response.ok('') : await inner(req);
      return res.change(headers: {
        'access-control-allow-origin': '*',
        'access-control-allow-methods': 'GET, OPTIONS',
      });
    };

Future<List<String>> _lanAddresses() async {
  try {
    final ifaces = await NetworkInterface.list(type: InternetAddressType.IPv4);
    return [
      for (final i in ifaces)
        for (final a in i.addresses)
          if (!a.isLoopback) a.address,
    ];
  } catch (_) {
    return [];
  }
}

const _page = '''<!doctype html>
<html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Link checker test server</title>
<style>
 body{font-family:system-ui,sans-serif;max-width:720px;margin:2rem auto;padding:0 1rem;line-height:1.5}
 form{display:flex;gap:.5rem}input{flex:1;padding:.6rem;font-size:1rem}
 button{padding:.6rem 1rem;font-size:1rem}
 .safe{color:#15803d}.suspicious{color:#b45309}.dangerous{color:#b91c1c}
 pre{background:#f4f4f5;padding:.75rem;overflow:auto;font-size:.85rem}
 li{margin:.2rem 0}
</style></head><body>
<h1>Link checker test server</h1>
<p>Expands a short link on this server and shows where it really goes, before you open it.
No AI model, no API keys.</p>
<form id="f"><input id="u" placeholder="bit.ly/example" autofocus>
<button>Check</button></form>
<div id="out"></div>
<script>
const esc=s=>String(s??'').replace(/[&<>"]/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;'}[c]));
document.getElementById('f').onsubmit=async e=>{
  e.preventDefault();
  const out=document.getElementById('out');
  out.textContent='Checking...';
  const r=await fetch('/api/check?url='+encodeURIComponent(document.getElementById('u').value));
  const d=await r.json();
  if(d.error){out.textContent=d.error;return;}
  const a=d.analysis||{};
  out.innerHTML='<h2 class="'+esc(d.status)+'">'+esc(d.status.toUpperCase())+'</h2>'+
   '<p>'+esc(a.securitySummary)+'</p>'+
   '<p><b>Final destination:</b> '+esc(d.finalUrl)+'</p>'+
   '<p><b>Expected page:</b> '+esc(a.expectedPageType)+' - '+esc(a.expectedBehavior)+'</p>'+
   '<ul>'+(a.securityBullets||[]).map(b=>'<li>'+esc(b)+'</li>').join('')+'</ul>'+
   '<h3>Redirect chain</h3><ol>'+d.redirects.map(h=>'<li>'+h.statusCode+' '+esc(h.url)+'</li>').join('')+'</ol>'+
   '<details><summary>Raw JSON</summary><pre>'+esc(JSON.stringify(d,null,2))+'</pre></details>';
};
</script></body></html>''';
