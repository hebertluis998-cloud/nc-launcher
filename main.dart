import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

// TROQUE: endereço do manifesto de versão da equipe (este é só um exemplo).
// Formato esperado: {"version": "1.2.3", "url": "https://.../jogo.zip"}
const kManifestUrl = 'https://novacapital.gg/launcher/manifest.json';
const kTermsUrl = 'https://novacapital.gg/termos-de-servico';
const kPrivacyUrl = 'https://novacapital.gg/politica-de-privacidade';
const kVersionFile = '.nova-capital-version';

// Paleta: asfalto, concreto, lâmpada de rua, giz e tijolo.
const asphalt = Color(0xFF14181F);
const concrete = Color(0xFF2A313B);
const lamp = Color(0xFFE8A33D);
const chalk = Color(0xFFEDEAE3);
const brick = Color(0xFFE5604D);

void main() => runApp(const LauncherApp());

class LauncherApp extends StatelessWidget {
  const LauncherApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Nova Capital',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          brightness: Brightness.dark,
          scaffoldBackgroundColor: asphalt,
          colorScheme: const ColorScheme.dark(
            primary: lamp,
            onPrimary: asphalt,
            surface: asphalt,
            error: brick,
          ),
        ),
        home: const LauncherPage(),
      );
}

enum Phase { checking, ready, updateAvailable, downloading, installing, error }

class LauncherPage extends StatefulWidget {
  const LauncherPage({super.key});

  @override
  State<LauncherPage> createState() => _LauncherPageState();
}

class _LauncherPageState extends State<LauncherPage> {
  Phase phase = Phase.checking;
  double progress = 0;
  String? installed, latest, zipUrl, error;
  Directory? gameDir;

  @override
  void initState() {
    super.initState();
    _check();
  }

  void _set(VoidCallback f) {
    if (mounted) setState(f);
  }

  void _fail(String message) => _set(() {
        error = message;
        phase = Phase.error;
      });

  Future<void> _check() async {
    _set(() {
      phase = Phase.checking;
      error = null;
    });
    try {
      final docs = await getApplicationDocumentsDirectory();
      gameDir = Directory('${docs.path}/game');
      final versionFile = File('${gameDir!.path}/$kVersionFile');
      installed =
          await versionFile.exists() ? (await versionFile.readAsString()).trim() : null;

      final res = await http
          .get(Uri.parse(kManifestUrl))
          .timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) throw 'status ${res.statusCode}';
      final manifest = jsonDecode(res.body) as Map<String, dynamic>;
      latest = manifest['version'] as String;
      zipUrl = manifest['url'] as String;
      _set(() => phase = installed == latest ? Phase.ready : Phase.updateAvailable);
    } catch (_) {
      _fail('Não foi possível verificar a versão. Confira sua internet e tente de novo.');
    }
  }

  Future<void> _update() async {
    _set(() {
      phase = Phase.downloading;
      progress = 0;
      error = null;
    });
    final client = http.Client();
    try {
      await gameDir!.create(recursive: true);
      final zip = File('${gameDir!.path}/update.zip');
      final res = await client.send(http.Request('GET', Uri.parse(zipUrl!)));
      if (res.statusCode != 200) throw 'status ${res.statusCode}';

      final total = res.contentLength ?? 0;
      var received = 0;
      final sink = zip.openWrite();
      await for (final chunk in res.stream) {
        sink.add(chunk);
        received += chunk.length;
        if (total > 0) _set(() => progress = received / total);
      }
      await sink.close();

      _set(() => phase = Phase.installing);
      await extractFileToDisk(zip.path, gameDir!.path);
      await zip.delete();
      await File('${gameDir!.path}/$kVersionFile').writeAsString(latest!);
      installed = latest;
      _set(() => phase = Phase.ready);
    } catch (_) {
      _fail('A atualização não terminou. Veja se há espaço livre no aparelho e tente de novo.');
    } finally {
      client.close();
    }
  }

  void _play() {
    // TODO: abrir o cliente Android do jogo quando ele existir
    // (por exemplo, via Intent para o pacote do cliente).
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('O cliente Android do jogo ainda não está disponível.')),
    );
  }

  Future<void> _open(String url) =>
      launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

  String get _status {
    switch (phase) {
      case Phase.checking:
        return 'Verificando atualizações';
      case Phase.ready:
        return 'Tudo atualizado';
      case Phase.updateAvailable:
        return 'Nova versão disponível: $latest';
      case Phase.downloading:
        return 'Baixando ${(progress * 100).round()}%';
      case Phase.installing:
        return 'Instalando arquivos';
      case Phase.error:
        return error ?? 'Algo deu errado.';
    }
  }

  String? get _buttonLabel {
    switch (phase) {
      case Phase.ready:
        return 'Jogar';
      case Phase.updateAvailable:
        return 'Atualizar';
      case Phase.error:
        return 'Tentar de novo';
      default:
        return null;
    }
  }

  VoidCallback? get _buttonAction {
    switch (phase) {
      case Phase.ready:
        return _play;
      case Phase.updateAvailable:
        return _update;
      case Phase.error:
        return _check;
      default:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = phase == Phase.downloading || phase == Phase.installing;
    final label = _buttonLabel;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Spacer(),
              const Text(
                'Nova Capital',
                style: TextStyle(
                    fontSize: 44, fontWeight: FontWeight.w800, letterSpacing: -1.5, color: chalk),
              ),
              const SizedBox(height: 4),
              Text(
                installed != null ? 'Versão instalada: $installed' : 'Ainda não instalado',
                style: TextStyle(color: chalk.withOpacity(0.6)),
              ),
              const Spacer(flex: 2),
              Text(
                _status,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: phase == Phase.error ? brick : chalk,
                ),
              ),
              const SizedBox(height: 14),
              if (busy)
                SizedBox(
                  height: 18,
                  width: double.infinity,
                  child: CustomPaint(
                    painter: LanePainter(phase == Phase.installing ? 1 : progress),
                  ),
                ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 56,
                child: FilledButton(
                  onPressed: label == null ? null : _buttonAction,
                  child: Text(label ?? 'Aguarde',
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  TextButton(
                      onPressed: () => _open(kTermsUrl), child: const Text('Termos de serviço')),
                  TextButton(
                      onPressed: () => _open(kPrivacyUrl),
                      child: const Text('Política de privacidade')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Barra de progresso desenhada como uma faixa de rua com a linha tracejada.
class LanePainter extends CustomPainter {
  final double value;
  LanePainter(this.value);

  @override
  void paint(Canvas canvas, Size size) {
    final road = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(4));
    canvas.drawRRect(road, Paint()..color = concrete);
    canvas.save();
    canvas.clipRRect(road);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width * value.clamp(0.0, 1.0), size.height),
      Paint()..color = lamp,
    );
    final dash = Paint()
      ..color = asphalt
      ..strokeWidth = 2;
    for (double x = 6; x < size.width; x += 22) {
      canvas.drawLine(Offset(x, size.height / 2), Offset(x + 10, size.height / 2), dash);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(LanePainter old) => old.value != value;
}
