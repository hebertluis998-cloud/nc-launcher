# Launcher Nova Capital (Android)

Projeto Flutter. O GitHub Actions (`.github/workflows/build-apk.yml`) gera o APK sozinho
a cada envio de arquivos, ou ao clicar em Run workflow na aba Actions.

Ajustes da equipe:
- `kManifestUrl` em `lib/main.dart`: endereço do manifesto, no formato
  `{"version": "1.2.3", "url": "https://.../jogo.zip"}`.
- `_play()` em `lib/main.dart`: abrir o cliente Android do jogo quando ele existir.
