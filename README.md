# ESP32 IoT — Flutter Web + MQTT

Aplicação web em Flutter para controlar e monitorar o ESP32 pelo HiveMQ Cloud. A interface é simples e contém somente os requisitos obrigatórios do projeto.

## Requisitos
- Flutter SDK instalado (não é necessário Android Studio nem Android SDK).
- Google Chrome ou outro navegador moderno.
- Acesso à internet.

## Como executar no navegador
1. Extraia o ZIP.
2. Abra a pasta `esp32_iot_flutter_web` no VS Code ou terminal.
3. Confira se o Flutter está instalado com `flutter doctor`.
4. Gere/complete a estrutura da plataforma Web (não instala nem configura Android):

   ```bash
   flutter create . --platforms=web
   ```

5. Baixe as dependências e execute no Chrome:

   ```bash
   flutter pub get
   flutter run -d chrome
   ```

Para gerar os arquivos estáticos de publicação web:

```bash
flutter build web
```

Os arquivos finais ficam em `build/web`. Publique essa pasta em um serviço de hospedagem estática que ofereça HTTPS.

## Conexão MQTT Web
O navegador não permite conexão MQTT TCP direta. Por isso, esta versão usa MQTT sobre WebSocket seguro (WSS):
- Host: `436ce1fa7ecd416c98446bce794c0d8d.s1.eu.hivemq.cloud`
- Porta: `8884`
- Caminho: `/mqtt`
- URL: `wss://436ce1fa7ecd416c98446bce794c0d8d.s1.eu.hivemq.cloud:8884/mqtt`
As credenciais são lidas de `lib/secrets.dart`, que não deve ser enviado ao GitHub.

Na primeira configuração, se `lib/secrets.dart` não existir, copie `lib/secrets.example.dart` para `lib/secrets.dart` e preencha usuário e senha. Informe também o identificador que substituirá `seu-nome` nos tópicos, por exemplo `wanderson`.

O Client ID é gerado automaticamente e limitado a 23 caracteres para compatibilidade com MQTT 3.1.1.

## Tópicos utilizados
O aplicativo assina:
- `iotaula/<seu-nome>/led/state`
- `iotaula/<seu-nome>/temp`
- `iotaula/<seu-nome>/status`

O aplicativo publica:
- `iotaula/<seu-nome>/led/set` — `ON` ou `OFF`
- `iotaula/<seu-nome>/msg` — JSON com `from` e `text`

## Funcionalidades incluídas
- Conectar/desconectar do broker e exibir estado da conexão.
- Enviar nome e mensagem para o display (limites de 15 e 16 caracteres).
- Controlar o LED e exibir o estado recebido do ESP32.
- Exibir temperatura e umidade atualizadas automaticamente.
- Exibir status online/offline do ESP32.
- Tratar erros e tentar reconectar automaticamente.

Não foram implementados os itens opcionais (gráfico, alerta de temperatura, histórico e persistência das configurações).

## Credenciais e Git
- Credenciais locais: `lib/secrets.dart`
- Modelo para configuração: `lib/secrets.example.dart`
- `lib/secrets.dart` está listado no `.gitignore`.

Se o arquivo já tiver sido adicionado ao Git anteriormente, remova-o do índice antes de enviar: `git rm --cached lib/secrets.dart`.

**Atenção:** o `.gitignore` impede que o arquivo seja versionado, mas não torna a senha secreta no aplicativo Web publicado. Como o Flutter Web roda no navegador, as credenciais usadas pelo cliente podem ser extraídas dos arquivos entregues ao navegador. Para proteger a senha de verdade, seria necessário intermediar o MQTT por um backend, mantendo a credencial somente no servidor.
