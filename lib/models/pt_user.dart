import 'package:cloud_firestore/cloud_firestore.dart';

class PTUser {
  final String id;
  final String fullName;
  final String email;
  final String role;
  final DateTime? createdAt;

  PTUser({
    required this.id,
    required this.fullName,
    required this.email,
    this.role = 'pt',
    this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'fullName': fullName,
      'email': email,
      'role': role,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : FieldValue.serverTimestamp(),
    };
  }

  factory PTUser.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return PTUser(
      id: doc.id,
      fullName: data['fullName'] ?? '',
      email: data['email'] ?? '',
      role: data['role'] ?? 'pt',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}
