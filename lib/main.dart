import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:http/http.dart' as http;
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// ====== PENGATURAN (ubah di sini lalu build ulang) ======
class Cfg {
  static const schoolName = 'SMK Bakti Idhata';
  static const appTitle = 'Ujian Berbasis Komputer';
  static const examHost = 'biexam.base44.app'; // hanya QR/link dari host ini yang diterima

  /// URL endpoint verifikasi PIN dari Base44 (isi setelah fitur PIN di Base44 jadi).
  /// Contoh: 'https://biexam.base44.app/functions/verifyPin'
  /// Jika dikosongkan, aplikasi memakai PIN cadangan lokal di bawah.
  static const pinVerifyUrl = '';

  /// Nama parameter di link soal yang berisi id/token paket (dicoba berurutan).
  /// Jika tidak ada di query, dipakai segmen terakhir path URL.
  static const paketQueryKeys = ['paket', 'token', 'id', 'package', 'code'];

  /// PIN cadangan lokal. Hanya dipakai jika pinVerifyUrl kosong.
  static const fallbackPin = '123456';

  /// PIN darurat jika internet mati saat layar terkunci. Kosongkan ('') untuk menonaktifkan.
  /// Catatan: PIN ini tertanam di APK, jadi hanya isi bila benar-benar perlu.
  static const emergencyPin = '';
  static const maxViolations = 5; // batas keluar-aplikasi sebelum layar terkunci
  static const primary = Color(0xFF5B2A86);
  static const accent = Color(0xFF2E9E3E);

  /// Domain yang boleh dibuka di dalam ujian (termasuk untuk proses login).
  static const navHosts = [
    'base44.app',
    'base44.com',
    'accounts.google.com',
    'google.com',
    'gstatic.com',
  ];
}

bool hostAllowed(String host) =>
    Cfg.navHosts.any((h) => host == h || host.endsWith('.$h'));

/// Ambil id/token paket soal dari link ujian.
String extractPaket(Uri u) {
  for (final k in Cfg.paketQueryKeys) {
    final v = u.queryParameters[k];
    if (v != null && v.isNotEmpty) return v;
  }
  final segs = u.pathSegments.where((e) => e.isNotEmpty).toList();
  return segs.isEmpty ? '' : segs.last;
}

enum PinResult { valid, invalid, tooMany, networkError }

/// Periksa PIN pengawas ke Base44 (PIN tidak pernah dikirim ke aplikasi).
Future<PinResult> verifyPin(Uri examUrl, String pin) async {
  if (Cfg.pinVerifyUrl.isEmpty) {
    return pin == Cfg.fallbackPin ? PinResult.valid : PinResult.invalid;
  }
  try {
    final res = await http
        .post(
          Uri.parse(Cfg.pinVerifyUrl),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'paket': extractPaket(examUrl), 'pin': pin}),
        )
        .timeout(const Duration(seconds: 10));
    if (res.statusCode == 429) return PinResult.tooMany;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      return res.statusCode >= 500 ? PinResult.networkError : PinResult.invalid;
    }
    final body = jsonDecode(res.body);
    final valid = body is Map &&
        (body['valid'] == true ||
            (body['data'] is Map && (body['data'] as Map)['valid'] == true));
    return valid ? PinResult.valid : PinResult.invalid;
  } catch (_) {
    if (Cfg.emergencyPin.isNotEmpty && pin == Cfg.emergencyPin) return PinResult.valid;
    return PinResult.networkError;
  }
}

/// Terima hanya https + host ujian yang tepat.
Uri? parseExamUri(String raw) {
  var t = raw.trim();
  if (t.isEmpty) return null;
  if (!t.contains('://')) t = 'https://$t';
  final u = Uri.tryParse(t);
  if (u == null || u.scheme != 'https' || u.host != Cfg.examHost) return null;
  return u;
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  runApp(const ExambroApp());
}

class ExambroApp extends StatelessWidget {
  const ExambroApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: Cfg.schoolName,
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: Cfg.primary),
          useMaterial3: true,
        ),
        home: const HomePage(),
      );
}

// ---------------------------------------------------------------- HOME
class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _ctrl = TextEditingController();
  String? _error;

  void _open(String raw) {
    final u = parseExamUri(raw);
    if (u == null) {
      setState(() => _error = 'Link tidak valid. Hanya link ${Cfg.examHost} yang diterima.');
      return;
    }
    setState(() => _error = null);
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => ExamPage(url: u)));
  }

  Future<void> _scan() async {
    final res = await Navigator.of(context)
        .push<String>(MaterialPageRoute(builder: (_) => const ScanPage()));
    if (res != null) _open(res);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset('assets/logo.png', width: 150, height: 150),
                  const SizedBox(height: 16),
                  Text(Cfg.schoolName,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 24, fontWeight: FontWeight.bold, color: Cfg.primary)),
                  const SizedBox(height: 4),
                  Text(Cfg.appTitle,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 16, color: Colors.black54)),
                  const SizedBox(height: 32),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                          backgroundColor: Cfg.primary,
                          padding: const EdgeInsets.symmetric(vertical: 16)),
                      onPressed: _scan,
                      icon: const Icon(Icons.qr_code_scanner),
                      label: const Text('Scan QR Ujian'),
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text('atau masukkan link manual',
                      style: TextStyle(color: Colors.black45)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _ctrl,
                    keyboardType: TextInputType.url,
                    decoration: InputDecoration(
                      hintText: 'https://${Cfg.examHost}/...',
                      errorText: _error,
                      border: const OutlineInputBorder(),
                    ),
                    onSubmitted: _open,
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                          foregroundColor: Cfg.accent,
                          padding: const EdgeInsets.symmetric(vertical: 14)),
                      onPressed: () => _open(_ctrl.text),
                      child: const Text('Mulai Ujian'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- SCAN QR
class ScanPage extends StatefulWidget {
  const ScanPage({super.key});
  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  bool _done = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan QR Ujian')),
      body: Stack(
        children: [
          MobileScanner(
            onDetect: (capture) {
              if (_done) return;
              for (final b in capture.barcodes) {
                final v = b.rawValue;
                if (v != null && parseExamUri(v) != null) {
                  _done = true;
                  Navigator.of(context).pop(v);
                  return;
                }
              }
              // QR dari domain lain diabaikan
            },
          ),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 32,
            child: Text(
              'Arahkan kamera ke QR paket soal',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white, fontSize: 16),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- UJIAN
class ExamPage extends StatefulWidget {
  final Uri url;
  const ExamPage({super.key, required this.url});
  @override
  State<ExamPage> createState() => _ExamPageState();
}

class _ExamPageState extends State<ExamPage> with WidgetsBindingObserver {
  static const _lock = MethodChannel('exambro/lock');

  int _violations = 0;
  bool _leftApp = false;
  bool _locked = false;
  final _pinCtrl = TextEditingController();
  String? _pinError;

  static const _blockCopyJs = '''
    ['copy','cut','paste','contextmenu','dragstart'].forEach(function(e){
      document.addEventListener(e,function(ev){ev.preventDefault();},true);
    });
  ''';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    WakelockPlus.enable();
    _lock.setMethodCallHandler((call) async {
      if (call.method == 'multiWindow' && call.arguments == true && mounted) {
        setState(() {
          _violations++;
          _locked = true; // split screen / jendela mengambang -> langsung kunci
        });
      }
    });
    _setLock(true);
  }

  Future<void> _setLock(bool on) async {
    try {
      await _lock.invokeMethod(on ? 'start' : 'stop');
    } catch (_) {
      // iOS / tidak didukung: abaikan
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _leftApp = true;
    } else if (state == AppLifecycleState.resumed && _leftApp) {
      _leftApp = false;
      setState(() {
        _violations++;
        if (_violations >= Cfg.maxViolations) _locked = true;
      });
      if (!_locked && mounted) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (_) => AlertDialog(
            title: const Text('Peringatan'),
            content: Text(
                'Anda keluar dari aplikasi ujian ($_violations/${Cfg.maxViolations}). '
                'Jika mencapai batas, layar akan terkunci dan harus dibuka pengawas.'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context), child: const Text('Mengerti'))
            ],
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    WakelockPlus.disable();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _lock.setMethodCallHandler(null);
    _setLock(false);
    _pinCtrl.dispose();
    super.dispose();
  }

  /// Menampilkan dialog PIN. true = PIN diverifikasi benar, false = dibatalkan.
  Future<bool> _askPin(String title) async {
    _pinCtrl.clear();
    String? error;
    bool loading = false;
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _pinCtrl,
                obscureText: true,
                enabled: !loading,
                maxLength: 8,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(hintText: 'PIN pengawas', errorText: error),
              ),
              if (loading) const LinearProgressIndicator(),
            ],
          ),
          actions: [
            TextButton(
                onPressed: loading ? null : () => Navigator.pop(ctx, false),
                child: const Text('Batal')),
            FilledButton(
              onPressed: loading
                  ? null
                  : () async {
                      if (_pinCtrl.text.isEmpty) return;
                      setD(() {
                        loading = true;
                        error = null;
                      });
                      final r = await verifyPin(widget.url, _pinCtrl.text);
                      if (!ctx.mounted) return;
                      if (r == PinResult.valid) {
                        Navigator.pop(ctx, true);
                        return;
                      }
                      setD(() {
                        loading = false;
                        _pinCtrl.clear();
                        error = switch (r) {
                          PinResult.tooMany => 'Terlalu banyak percobaan. Tunggu 1 menit.',
                          PinResult.networkError =>
                            'Tidak dapat memeriksa PIN. Periksa koneksi internet.',
                          _ => 'PIN salah',
                        };
                      });
                    },
              child: const Text('OK'),
            ),
          ],
        ),
      ),
    );
    return ok ?? false;
  }

  Future<void> _exit() async {
    if (await _askPin('Keluar dari ujian')) {
      if (mounted) Navigator.of(context).pop();
    }
  }

  Future<void> _unlock() async {
    if (await _askPin('Buka kunci (pengawas)')) {
      setState(() {
        _locked = false;
        _violations = 0;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false, // tombol back diblokir
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Stack(
            children: [
              InAppWebView(
                initialUrlRequest: URLRequest(url: WebUri.uri(widget.url)),
                initialSettings: InAppWebViewSettings(
                  javaScriptEnabled: true,
                  useShouldOverrideUrlLoading: true,
                  supportZoom: false,
                  disableContextMenu: true,
                  allowsInlineMediaPlayback: true,
                  mediaPlaybackRequiresUserGesture: true,
                  javaScriptCanOpenWindowsAutomatically: false,
                  supportMultipleWindows: false,
                ),
                initialUserScripts: UnmodifiableListView([
                  UserScript(
                    source: _blockCopyJs,
                    injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
                  ),
                ]),
                shouldOverrideUrlLoading: (controller, action) async {
                  final u = action.request.url;
                  if (u == null) return NavigationActionPolicy.CANCEL;
                  if (u.scheme == 'about') return NavigationActionPolicy.ALLOW;
                  if (u.scheme == 'https' && hostAllowed(u.host)) {
                    return NavigationActionPolicy.ALLOW;
                  }
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Halaman ini tidak diizinkan.')));
                  }
                  return NavigationActionPolicy.CANCEL;
                },
                onCreateWindow: (controller, action) async => false,
              ),
              // Tombol keluar kecil (butuh PIN pengawas)
              Positioned(
                top: 4,
                right: 4,
                child: Opacity(
                  opacity: 0.35,
                  child: IconButton(
                    icon: const Icon(Icons.exit_to_app),
                    tooltip: 'Keluar (pengawas)',
                    onPressed: _exit,
                  ),
                ),
              ),
              if (_locked)
                Positioned.fill(
                  child: Container(
                    color: Cfg.primary,
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.lock, color: Colors.white, size: 64),
                        const SizedBox(height: 16),
                        const Text('Ujian Dikunci',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 24,
                                fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        const Text(
                          'Anda terdeteksi keluar dari aplikasi berulang kali.\nHubungi pengawas untuk membuka kunci.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white70),
                        ),
                        if (_pinError != null) ...[
                          const SizedBox(height: 8),
                          Text(_pinError!, style: const TextStyle(color: Colors.yellow)),
                        ],
                        const SizedBox(height: 24),
                        FilledButton(
                          style: FilledButton.styleFrom(
                              backgroundColor: Colors.white, foregroundColor: Cfg.primary),
                          onPressed: _unlock,
                          child: const Text('Buka kunci (pengawas)'),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
