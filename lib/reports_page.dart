import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

// ===== Reports Page =====
class ReportsPage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser!;
    return Scaffold(
      appBar: AppBar(title: Text('التقارير')),
      body: StreamBuilder(
        stream: FirebaseDatabase.instance
            .ref('users/${user.uid}/reports')
            .onValue,
        builder: (context, AsyncSnapshot snapshot) {
          if (!snapshot.hasData ||
              snapshot.data!.snapshot.value == null) {
            return Center(child: Text('لا توجد تقارير'));
          }
          Map reports = snapshot.data!.snapshot.value;
          return ListView(
            padding: EdgeInsets.all(16),
            children: reports.entries.map((e) {
              final report = Map.from(e.value);
              return Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('تقرير ${e.key}',
                          style: TextStyle(
                              fontSize: 20, fontWeight: FontWeight.bold)),
                      Divider(),
                      Text('متوسط النبض: ${report['avgHeartRate']} bpm'),
                      Text('متوسط الحرارة: ${report['avgTemp']}°C'),
                      Text('متوسط الأكسجين: ${report['avgOxygen']}%'),
                      Text('عدد التنبيهات: ${report['alertsCount']}'),
                    ],
                  ),
                ),
              );
            }).toList(),
          );
        },
      ),
    );
  }
}
