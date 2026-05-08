import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

// ===== History Page =====
class HistoryPage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser!;
    return Scaffold(
      appBar: AppBar(title: Text('السجل')),
      body: StreamBuilder(
        stream: FirebaseDatabase.instance
            .ref('users/${user.uid}/history')
            .limitToLast(50)
            .onValue,
        builder: (context, AsyncSnapshot snapshot) {
          if (!snapshot.hasData ||
              snapshot.data!.snapshot.value == null) {
            return Center(child: Text('لا توجد بيانات'));
          }
          Map data = snapshot.data!.snapshot.value;
          List items = data.entries
              .map((e) => {'key': e.key, ...Map.from(e.value)})
              .toList()
            ..sort((a, b) => b['key'].compareTo(a['key']));
          return ListView.builder(
            itemCount: items.length,
            itemBuilder: (context, i) {
              final item = items[i];
              return Card(
                margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: ListTile(
                  leading: Icon(Icons.history, color: Colors.blue),
                  title: Text(item['date'] ?? 'غير محدد'),
                  subtitle: Text(
                      'نبض: ${item['heartRate']} | حرارة: ${item['temperature']}°C | أكسجين: ${item['oxygen']}%'),
                ),
              );
            },
          );
        },
      ),
    );
  }
}