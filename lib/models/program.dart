import 'package:cloud_firestore/cloud_firestore.dart';

class Program {
  final String id;
  final String phaseName; // VD: "Phase 3 - Strength"
  final int totalWeeks; // VD: 8
  final String? notes;
  final DateTime? createdAt;

  Program({
    required this.id,
    required this.phaseName,
    this.totalWeeks = 8,
    this.notes,
    this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'phaseName': phaseName,
      'totalWeeks': totalWeeks,
      'notes': notes,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : FieldValue.serverTimestamp(),
    };
  }

  factory Program.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return Program(
      id: doc.id,
      phaseName: data['phaseName'] ?? 'Giai đoạn mới',
      totalWeeks: (data['totalWeeks'] as num?)?.toInt() ?? 8,
      notes: data['notes'],
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}
