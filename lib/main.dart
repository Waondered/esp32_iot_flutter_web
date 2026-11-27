import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_browser_client.dart';
import 'secrets.dart';

void main() => runApp(const IoTApp());

class IoTApp extends StatelessWidget {
  const IoTApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'ESP32 IoT',
      theme: ThemeData(
        useMaterial3: false,
        scaffoldBackgroundColor: Colors.white,
        colorScheme: const ColorScheme.light(
          primary: Colors.black,
          onPrimary: Colors.white,
          surface: Colors.white,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: Colors.black,
          elevation: 0,
        ),
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(borderRadius: BorderRadius.zero),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.zero,
            borderSide: BorderSide(color: Colors.black26),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.zero,
            borderSide: BorderSide(color: Colors.black),
          ),
          isDense: true,
        ),
      ),
      home: const DashboardPage(),
    );
  }
}

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  static const defaultHost =
      '436ce1fa7ecd416c98446bce794c0d8d.s1.eu.hivemq.cloud';

  final _hostController = TextEditingController(text: defaultHost);
  final _portController = TextEditingController(text: '8884');
  final _usernameController = TextEditingController(text: BrokerSecrets.username);
  final _passwordController = TextEditingController(text: BrokerSecrets.password);
  final _topicNameController = TextEditingController(text: 'wanderson-cruz');
  final _senderController = TextEditingController();
  final _messageController = TextEditingController();

  MqttBrowserClient? _client;
  bool _connecting = false;
  bool _connected = false;
  bool _manualDisconnect = false;
  bool? _ledOn;
  bool? _deviceOnline;
  double? _temperature;
  double? _humidity;
  String _connectionMessage = 'Desconectado';
  String? _errorMessage;

  String get _prefix => 'iotaula/${_topicNameController.text.trim()}';

  @override
  void dispose() {
    _client?.disconnect();
    _hostController.dispose();
    _portController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _topicNameController.dispose();
    _senderController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  String _newClientId() {
    final safeName = _topicNameController.text
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9_-]'), '');
    final rawName = safeName.isEmpty ? 'aluno' : safeName;
    final namePart = rawName.length > 8 ? rawName.substring(0, 8) : rawName;
    final timePart = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
    return 'app-$namePart-${timePart.substring(timePart.length - 8)}';
  }

  Future<void> _connect() async {
    if (_connecting || _connected) return;

    final host = _hostController.text.trim();
    final username = _usernameController.text.trim();
    final password = _passwordController.text;
    final topicName = _topicNameController.text.trim();
    final port = int.tryParse(_portController.text.trim());

    if (host.isEmpty || username.isEmpty || password.isEmpty ||
        topicName.isEmpty || port == null || port < 1 || port > 65535) {
      setState(() => _errorMessage =
          'Preencha todos os campos.');
      return;
    }
    if (!RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(topicName)) {
      setState(() => _errorMessage =
          'Identificador inválido.');
      return;
    }

    _manualDisconnect = false;
    setState(() {
      _connecting = true;
      _connectionMessage = 'Conectando...';
      _errorMessage = null;
    });

    final clientId = _newClientId();
    final client = MqttBrowserClient('wss://$host/mqtt', clientId)
      ..port = port
      ..websocketProtocols = MqttClientConstants.protocolsSingleDefault
      ..setProtocolV311()
      ..logging(on: false)
      ..keepAlivePeriod = 30
      ..connectTimeoutPeriod = 10000
      ..autoReconnect = true
      ..resubscribeOnAutoReconnect = true
      ..onAutoReconnect = _onAutoReconnect
      ..onAutoReconnected = _onAutoReconnected
      ..onDisconnected = _onDisconnected
      ..connectionMessage = MqttConnectMessage()
          .withClientIdentifier(clientId)
          .startClean();

    _client = client;

    try {
      final status = await client.connect(username, password);
      if (status?.state != MqttConnectionState.connected) {
        throw Exception('O broker recusou a conexão. Verifique as credenciais.');
      }

      if (!mounted) return;
      setState(() {
        _connected = true;
        _connecting = false;
        _connectionMessage = 'Conectado';
        _errorMessage = null;
      });

      _subscribeToTopics(client);
    } catch (e) {
      _manualDisconnect = true;
      client.disconnect();
      if (!mounted) return;
      setState(() {
        _connected = false;
        _connecting = false;
        _connectionMessage = 'Erro na conexão';
        _errorMessage = 'Não foi possível conectar. Confira os dados e a internet. ($e)';
      });
    }
  }

  void _subscribeToTopics(MqttBrowserClient client) {
    final topics = [
      '$_prefix/led/state',
      '$_prefix/temp',
      '$_prefix/status',
    ];
    for (final topic in topics) {
      client.subscribe(topic, MqttQos.atLeastOnce);
    }

    client.updates?.listen((events) {
      for (final event in events) {
        final publishMessage = event.payload as MqttPublishMessage;
        final payload = MqttPublishPayload.bytesToStringAsString(
          publishMessage.payload.message,
        );
        _handleMessage(event.topic, payload);
      }
    });
  }

  void _handleMessage(String topic, String payload) {
    if (!mounted) return;
    setState(() {
      if (topic == '$_prefix/led/state') {
        if (payload.trim() == 'ON') _ledOn = true;
        if (payload.trim() == 'OFF') _ledOn = false;
      } else if (topic == '$_prefix/status') {
        if (payload.trim() == 'online') _deviceOnline = true;
        if (payload.trim() == 'offline') _deviceOnline = false;
      } else if (topic == '$_prefix/temp') {
        try {
          final data = jsonDecode(payload) as Map<String, dynamic>;
          final temp = data['t'];
          final humidity = data['h'];
          if (temp is num) _temperature = temp.toDouble();
          if (humidity is num) _humidity = humidity.toDouble();
        } catch (_) {
          _errorMessage = 'O ESP32 enviou uma leitura de temperatura inválida.';
        }
      }
    });
  }

  void _onAutoReconnect() {
    if (!mounted) return;
    setState(() {
      _connected = false;
      _connectionMessage = 'Reconectando...';
    });
  }

  void _onAutoReconnected() {
    if (!mounted) return;
    setState(() {
      _connected = true;
      _connectionMessage = 'Conectado';
      _errorMessage = null;
    });
  }

  void _onDisconnected() {
    if (!mounted) return;
    setState(() {
      _connected = false;
      if (!_manualDisconnect && !_connecting && _connectionMessage != 'Reconectando...') {
        _connectionMessage = 'Desconectado';
        _errorMessage ??= 'A conexão com o broker foi interrompida.';
      }
    });
  }

  void _disconnect() {
    _manualDisconnect = true;
    _client?.disconnect();
    setState(() {
      _connected = false;
      _connecting = false;
      _connectionMessage = 'Desconectado';
      _errorMessage = null;
    });
  }

  void _publish(String topic, String payload) {
    final client = _client;
    if (!_connected || client == null) {
      setState(() => _errorMessage = 'Conecte-se ao broker antes de enviar comandos.');
      return;
    }
    final builder = MqttClientPayloadBuilder()..addString(payload);
    client.publishMessage(topic, MqttQos.atLeastOnce, builder.payload!);
  }

  void _sendDisplayMessage() {
    final sender = _senderController.text.trim();
    final message = _messageController.text.trim();
    if (sender.isEmpty || message.isEmpty) {
      setState(() => _errorMessage = 'Preencha o nome e a mensagem do display.');
      return;
    }
    final payload = jsonEncode({'from': sender, 'text': message});
    _publish('$_prefix/msg', payload);
    FocusScope.of(context).unfocus();
  }

  void _toggleLed() {
    if (_ledOn == null) {
      setState(() => _errorMessage = 'Aguardando o estado atual do LED.');
      return;
    }
    _publish('$_prefix/led/set', _ledOn! ? 'OFF' : 'ON');
  }

  Widget _section(String title, Widget child) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }

  Widget _field(String label, TextEditingController controller,
      {bool obscure = false, int? maxLength, TextInputType? keyboardType}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: controller,
        obscureText: obscure,
        maxLength: maxLength,
        keyboardType: keyboardType,
        decoration: InputDecoration(labelText: label, counterText: ''),
      ),
    );
  }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('ESP32 IoT'),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              children: [
            _section(
              'Conexão MQTT',
              Column(
                children: [
                  _field('Host', _hostController),
                  Row(children: [
                    Expanded(child: _field('Porta', _portController, keyboardType: TextInputType.number)),
                    const SizedBox(width: 10),
                    Expanded(child: _field('Usuário', _usernameController)),
                  ]),
                  _field('Senha', _passwordController, obscure: true),
                  _field('Identificador do tópico', _topicNameController),
                  Row(children: [
                    Icon(
                      _connected ? Icons.circle : Icons.circle_outlined,
                      size: 12,
                      color: _connected ? Colors.green : Colors.grey,
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: Text(_connectionMessage)),
                    if (_connecting)
                      const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                  ]),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _connecting ? null : (_connected ? _disconnect : _connect),
                      child: Text(_connected ? 'Desconectar' : 'Conectar'),
                    ),
                  ),
                ],
              ),
            ),
            if (_errorMessage != null)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  border: Border.all(color: Colors.red.shade200),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(_errorMessage!, style: TextStyle(color: Colors.red.shade800)),
              ),
            _section(
              'Display',
              Column(children: [
                _field('Nome (até 15 caracteres)', _senderController, maxLength: 15),
                _field('Mensagem (até 16 caracteres)', _messageController, maxLength: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.tonal(
                    onPressed: _connected ? _sendDisplayMessage : null,
                    child: const Text('Enviar mensagem'),
                  ),
                ),
              ]),
            ),
            _section(
              'LED',
              Row(children: [
                Expanded(
                  child: Text(
                    _ledOn == null ? 'Aguardando...'  : (_ledOn! ? 'Ligado (ON)' : 'Desligado (OFF)'),
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
                Switch(value: _ledOn ?? false, onChanged: _connected && _ledOn != null ? (_) => _toggleLed() : null),
              ]),
            ),
            _section(
              'Leituras do sensor',
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Temperatura: ${_temperature == null ? '--' : '${_temperature!.toStringAsFixed(1)} °C'}', style: const TextStyle(fontSize: 18)),
                const SizedBox(height: 8),
                Text('Umidade: ${_humidity == null ? '--' : '${_humidity!.toStringAsFixed(1)} %'}', style: const TextStyle(fontSize: 18)),
              ]),
            ),
            _section(
              'Dispositivo ESP32',
              Row(children: [
                Icon(Icons.circle, size: 12, color: _deviceOnline == null ? Colors.grey : (_deviceOnline! ? Colors.green : Colors.red)),
                const SizedBox(width: 8),
                Text(_deviceOnline == null ? 'Desconhecido' : (_deviceOnline! ? 'Online' : 'Offline')),
              ]),
            ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
