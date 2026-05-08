import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter_bluetooth_serial/flutter_bluetooth_serial.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:intl/intl.dart';
import 'dart:convert';
import 'dart:async';
import 'dart:math';

import '../main.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class DashboardPage extends StatefulWidget {
  @override
  _DashboardPageState createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  // Bluetooth
  BluetoothConnection? connection;
  bool isConnected = false;
  List<BluetoothDevice> devices = [];

  // Data
  double heartRate = 0;
  double temperature = 0;
  double oxygen = 0;
  bool alertStatus = false;
  String deviceId = 'Watch_001';

  double latitude = 0.0;
  double longitude = 0.0;
  String emergencyPhone = '';

  // Test Mode
  Timer? testTimer;
  bool isTestMode = false;
  Random random = Random();

  @override
  void initState() {
    super.initState();
    _requestPermissions();
    _loadEmergencyPhone();
    _startLocationTracking();
  }

  // ✅ FIX 1: Request all required permissions including Bluetooth
  Future<void> _requestPermissions() async {
    await [
      Permission.location,
      Permission.sms,
      Permission.bluetooth,
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
    ].request();
  }

  Future<void> _loadEmergencyPhone() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      final snapshot = await FirebaseDatabase.instance
          .ref('users/${user.uid}/profile/emergencyContact')
          .get();
      if (snapshot.exists) {
        setState(() => emergencyPhone = snapshot.value.toString());
      }
    }
  }

  // ✅ FIX 2: Check location service before getting position
  Future<void> _startLocationTracking() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        print('Location services are disabled.');
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) return;
      }
      if (permission == LocationPermission.deniedForever) return;

      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      setState(() {
        latitude = position.latitude;
        longitude = position.longitude;
      });
    } catch (e) {
      print('Location error: $e');
    }
  }

  // ===== SMS =====
  Future<void> _sendEmergencySMS() async {
    if (emergencyPhone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('❌ رقم الطوارئ غير محدد')),
      );
      return;
    }

    final String message = '''
⚠️ EMERGENCY ALERT!

Heart Rate: ${heartRate.toInt()} bpm
Temperature: ${temperature.toStringAsFixed(1)}°C
SpO2: ${oxygen.toInt()}%

Location:
https://www.google.com/maps/search/?api=1&query=$latitude,$longitude

Time: ${DateFormat('yyyy-MM-dd HH:mm:ss').format(DateTime.now())}
''';

    final Uri smsUri = Uri(
      scheme: 'sms',
      path: emergencyPhone,
      queryParameters: {'body': message},
    );

    try {
      if (await canLaunchUrl(smsUri)) {
        await launchUrl(smsUri);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('✅ تم فتح تطبيق الرسائل')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('❌ لا يمكن فتح تطبيق الرسائل')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('❌ فشل إرسال الرسالة')),
      );
    }
  }

  // ===== TEST MODE =====
  void toggleTestMode() {
    if (isTestMode) {
      stopTestMode();
    } else {
      startTestMode();
    }
  }

  void startTestMode() {
    setState(() {
      isTestMode = true;
      deviceId = 'TestMode_001';
    });
    testTimer = Timer.periodic(Duration(seconds: 2), (timer) {
      generateTestData();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('🧪 وضع الاختبار مفعّل'),
        backgroundColor: Colors.green,
      ),
    );
  }

  void stopTestMode() {
    testTimer?.cancel();
    setState(() {
      isTestMode = false;
      deviceId = 'Watch_001';
      heartRate = 0;
      temperature = 0;
      oxygen = 0;
      alertStatus = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('⏹️ وضع الاختبار أوقف'),
        backgroundColor: Colors.orange,
      ),
    );
  }

  void generateTestData() {
    setState(() {
      heartRate = 60 + random.nextDouble() * 40;
      temperature = 36.0 + random.nextDouble() * 1.5;
      oxygen = 95 + random.nextDouble() * 4;
      alertStatus = random.nextDouble() < 0.1;
    });
    _sendToFirebase({
      'deviceId': deviceId,
      'heartRate': heartRate,
      'temperature': temperature,
      'oxygen': oxygen,
      'alert': alertStatus,
      'emergency': false,
    });
    if (alertStatus) {
      _showNotification('⚠️ تنبيه تجريبي', 'القراءات خارج النطاق الطبيعي');
    }
  }

  // ===== BLUETOOTH =====

  // ✅ FIX 3: try/catch + permission check before getBondedDevices (Android 12+)
  Future<void> _getDevices() async {
    try {
      if (await Permission.bluetoothConnect.isDenied) {
        await Permission.bluetoothConnect.request();
      }

      if (await Permission.bluetoothConnect.isGranted) {
        devices = await FlutterBluetoothSerial.instance.getBondedDevices();
        if (mounted) setState(() {});
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('❌ Bluetooth permission denied')),
          );
        }
      }
    } catch (e) {
      print('Bluetooth error: $e');
    }
  }

  Future<void> _connectToDevice(BluetoothDevice device) async {
    try {
      connection = await BluetoothConnection.toAddress(device.address);
      setState(() {
        isConnected = true;
        deviceId = device.name ?? 'Watch_001';
      });
      if (isTestMode) stopTestMode();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('✅ متصل بـ ${device.name}')),
      );
      _listenToData();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('❌ فشل الاتصال')),
      );
    }
  }

  // ✅ FIX 4: Null-safe check before accessing connection.input
  void _listenToData() {
    if (connection?.input == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('❌ لا يوجد stream بيانات')),
      );
      return;
    }

    connection!.input!.listen((data) {
      String dataString = String.fromCharCodes(data);
      _processData(dataString);
    }).onDone(() {
      if (mounted) {
        setState(() => isConnected = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('🔌 تم قطع الاتصال')),
        );
      }
    });
  }

  void _processData(String data) {
    try {
      final jsonData = jsonDecode(data);
      setState(() {
        deviceId = jsonData['deviceId'] ?? '';
        heartRate = (jsonData['heartRate'] ?? 0).toDouble();
        temperature = (jsonData['temperature'] ?? 0).toDouble();
        oxygen = (jsonData['oxygen'] ?? 0).toDouble();
        alertStatus = jsonData['alert'] ?? false;
      });
      _sendToFirebase(jsonData);
      if (jsonData['emergency'] == true) _handleEmergency();
      if (alertStatus) _showNotification('⚠️ تحذير صحي', 'القراءات غير طبيعية');
    } catch (e) {
      print('Parse error: $e');
    }
  }

  Future<void> _sendToFirebase(Map<String, dynamic> data) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final ref = FirebaseDatabase.instance.ref('users/${user.uid}');
    final timestamp = DateTime.now().millisecondsSinceEpoch;

    await ref.child('realtime').set({
      'heartRate': data['heartRate'],
      'temperature': data['temperature'],
      'oxygen': data['oxygen'],
      'alert': data['alert'],
      'latitude': latitude,
      'longitude': longitude,
      'timestamp': timestamp,
      'deviceId': data['deviceId'],
    });

    await ref.child('history').push().set({
      'heartRate': data['heartRate'],
      'temperature': data['temperature'],
      'oxygen': data['oxygen'],
      'date': DateFormat('yyyy-MM-dd HH:mm:ss').format(DateTime.now()),
      'latitude': latitude,
      'longitude': longitude,
    });
  }

  Future<void> _handleEmergency() async {
    await _showNotification('🚨 حالة طوارئ!', 'تم إرسال رسالة SMS');

    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      await FirebaseDatabase.instance
          .ref('users/${user.uid}/alerts')
          .push()
          .set({
        'type': 'EMERGENCY',
        'heartRate': heartRate,
        'temperature': temperature,
        'oxygen': oxygen,
        'latitude': latitude,
        'longitude': longitude,
        'timestamp': DateTime.now().millisecondsSinceEpoch,
        'handled': false,
      });
    }

    await _sendEmergencySMS();
  }

  Future<void> _showNotification(String title, String body) async {
    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
      'health_channel',
      'Health Alerts',
      importance: Importance.max,
      priority: Priority.high,
    );
    await notificationsPlugin.show(
      0,
      title,
      body,
      NotificationDetails(android: androidDetails),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('لوحة التحكم'),
        actions: [
          if (!isConnected)
            IconButton(
              icon: Icon(Icons.bluetooth),
              tooltip: 'اتصال بالساعة',
              onPressed: _showDevicesDialog,
            ),
          if (isConnected)
            IconButton(
              icon: Icon(Icons.bluetooth_connected, color: Colors.green),
              tooltip: 'متصل',
              onPressed: _showDevicesDialog,
            ),
        ],
      ),
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: EdgeInsets.all(16),
            child: Column(
              children: [
                // Status Card
                Card(
                  color: alertStatus
                      ? Colors.red.shade100
                      : Colors.green.shade100,
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Icon(
                          alertStatus ? Icons.warning : Icons.check_circle,
                          color: alertStatus ? Colors.red : Colors.green,
                          size: 32,
                        ),
                        SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                alertStatus ? 'تحذير!' : 'الحالة طبيعية',
                                style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold),
                              ),
                              Text('الجهاز: $deviceId'),
                              if (isTestMode)
                                Container(
                                  margin: EdgeInsets.only(top: 4),
                                  padding: EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.blue,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text('🧪 وضع الاختبار',
                                      style: TextStyle(
                                          color: Colors.white, fontSize: 12)),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                SizedBox(height: 16),

                // Emergency Button
                SizedBox(
                  width: double.infinity,
                  height: 60,
                  child: ElevatedButton.icon(
                    onPressed: _handleEmergency,
                    icon: Icon(Icons.emergency, size: 32),
                    label: Text('🚨 حالة طوارئ',
                        style: TextStyle(fontSize: 20)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),

                SizedBox(height: 16),

                // Health Cards
                _buildHealthCard(
                    'نبض القلب',
                    heartRate > 0 ? '${heartRate.toInt()}' : '--',
                    'bpm',
                    Icons.favorite,
                    Colors.red,
                    heartRate > 120 || (heartRate < 50 && heartRate > 0)),
                _buildHealthCard(
                    'درجة الحرارة',
                    temperature > 0
                        ? temperature.toStringAsFixed(1)
                        : '--',
                    '°C',
                    Icons.thermostat,
                    Colors.orange,
                    temperature > 38 || temperature < 35),
                _buildHealthCard(
                    'نسبة الأكسجين',
                    oxygen > 0 ? '${oxygen.toInt()}' : '--',
                    '%',
                    Icons.air,
                    Colors.blue,
                    oxygen < 90 && oxygen > 0),
              ],
            ),
          ),

          // Floating Test Button
          Positioned(
            right: 16,
            top: 16,
            child: FloatingActionButton(
              onPressed: toggleTestMode,
              backgroundColor: isTestMode ? Colors.orange : Colors.blue,
              child: Icon(isTestMode ? Icons.stop : Icons.science),
              tooltip: isTestMode ? 'إيقاف الاختبار' : 'وضع الاختبار',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHealthCard(String title, String value, String unit,
      IconData icon, Color color, bool isAlert) {
    return Card(
      elevation: 4,
      margin: EdgeInsets.only(bottom: 16),
      color: isAlert ? Colors.red.shade50 : null,
      child: Padding(
        padding: EdgeInsets.all(20),
        child: Row(
          children: [
            Container(
              padding: EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withOpacity(0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 32),
            ),
            SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style:
                          TextStyle(fontSize: 16, color: Colors.grey[600])),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(value,
                          style: TextStyle(
                              fontSize: 32, fontWeight: FontWeight.bold)),
                      SizedBox(width: 4),
                      Padding(
                        padding: EdgeInsets.only(bottom: 6),
                        child: Text(unit,
                            style: TextStyle(
                                fontSize: 16, color: Colors.grey[600])),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (isAlert) Icon(Icons.warning, color: Colors.red, size: 32),
          ],
        ),
      ),
    );
  }

  void _showDevicesDialog() {
    _getDevices();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('اتصال بالساعة'),
        content: Container(
          width: double.maxFinite,
          child: devices.isEmpty
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.bluetooth_disabled,
                        size: 64, color: Colors.grey),
                    SizedBox(height: 16),
                    Text('لا توجد أجهزة Bluetooth'),
                  ],
                )
              : ListView.builder(
                  shrinkWrap: true,
                  itemCount: devices.length,
                  itemBuilder: (context, i) {
                    final device = devices[i];
                    return ListTile(
                      leading: Icon(Icons.watch),
                      title: Text(device.name ?? 'غير معروف'),
                      subtitle: Text(device.address),
                      onTap: () {
                        Navigator.pop(context);
                        _connectToDevice(device);
                      },
                    );
                  },
                ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _getDevices();
            },
            child: Text('تحديث'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('إلغاء'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    testTimer?.cancel();
    connection?.dispose();
    super.dispose();
  }
}