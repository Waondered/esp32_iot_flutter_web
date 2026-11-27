# ESP32 IoT — Flutter Web

Aplicação Flutter Web para controlar e monitorar o ESP32 por MQTT usando o HiveMQ Cloud.

## Requisitos

- Flutter SDK
- Google Chrome
- Git

Não é necessário Android Studio.

## Clonar o repositório

```bash
git clone URL_DO_REPOSITORIO
cd NOME_DO_REPOSITORIO
```

## Configurar as credenciais

Crie `lib/secrets.dart` e informe as credenciais do broker:

```dart
class BrokerSecrets {
  static const username = 'SEU_USUARIO';
  static const password = 'SUA_SENHA';
}
```

## Executar no navegador

Na raiz do projeto, execute:

```bash
flutter pub get
flutter run -d chrome
```

## Conexão MQTT

A aplicação utiliza MQTT sobre WebSocket seguro:

- **Host:** `436ce1fa7ecd416c98446bce794c0d8d.s1.eu.hivemq.cloud`
- **Porta:** `8884`
- **Caminho:** `/mqtt`
- **Usuário e senha:** definidos em `lib/secrets.dart`

O Client ID é gerado automaticamente pelo aplicativo.
