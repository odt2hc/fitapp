import 'dart:convert';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/biometrics.dart';
import '../models/client.dart';
import '../models/shared_profile.dart';
import 'firestore_service.dart';

/// Dịch vụ chia sẻ hồ sơ học viên giữa người dùng ở chế độ CHỈ XEM (Read-Only).
class ProfileShareService {
  static const String _collectionName = 'shared_profiles';
  static const String _savedPrefsPrefix = 'fitapp_saved_shared_profiles_';
  static const String _codeAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  static final Random _random = Random.secure();
  static final RegExp _fitCodeRegex = RegExp(
    r'FIT[-_ ]?([A-Z0-9]{6})\b',
    caseSensitive: false,
  );
  static final RegExp _bareCodeRegex = RegExp(
    r'^([A-Z0-9]{6})$',
    caseSensitive: false,
  );

  FirebaseFirestore get _db => FirebaseFirestore.instance;

  /// Tạo mã chia sẻ ngắn gọn dạng FIT-XXXXXX (loại bỏ ký tự dễ nhầm 0/O/1/I).
  static String generateShareCode() {
    final buffer = StringBuffer('FIT-');
    for (int i = 0; i < 6; i++) {
      buffer.write(_codeAlphabet[_random.nextInt(_codeAlphabet.length)]);
    }
    return buffer.toString();
  }

  /// Trích xuất mã FIT-XXXXXX chuẩn từ mã nhập tay, URL web hoặc đoạn tin nhắn Zalo/Messenger.
  static String? extractShareCode(String rawInput) {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) return null;

    // 1. Kiểm tra query ?share=... nếu là URL
    final uri = Uri.tryParse(trimmed);
    if (uri != null && uri.queryParameters.containsKey('share')) {
      final qp = uri.queryParameters['share'] ?? '';
      final fromParam = _normalizeMatch(qp);
      if (fromParam != null) return fromParam;
    }

    // 2. Quét pattern FIT-XXXXXX trong toàn chuỗi / đoạn chat dán vào
    final fitMatch = _fitCodeRegex.firstMatch(trimmed);
    if (fitMatch != null) {
      return 'FIT-${fitMatch.group(1)!.toUpperCase()}';
    }

    // 3. Nếu người dùng chỉ nhập 6 ký tự cuối (không có FIT-)
    final bareMatch = _bareCodeRegex.firstMatch(trimmed);
    if (bareMatch != null) {
      return 'FIT-${bareMatch.group(1)!.toUpperCase()}';
    }

    return null;
  }

  static String? _normalizeMatch(String input) {
    final clean = input.trim();
    final fitMatch = _fitCodeRegex.firstMatch(clean);
    if (fitMatch != null) return 'FIT-${fitMatch.group(1)!.toUpperCase()}';
    final bareMatch = _bareCodeRegex.firstMatch(clean);
    if (bareMatch != null) return 'FIT-${bareMatch.group(1)!.toUpperCase()}';
    return null;
  }

  static String buildShareUrl(String shareCode) =>
      'https://fitapp-pt.web.app/?share=$shareCode';

  static String buildShareMessage({
    required String clientName,
    required String ownerName,
    required String shareCode,
  }) {
    final url = buildShareUrl(shareCode);
    return 'FitApp — Chia sẻ hồ sơ "$clientName" (Chế độ Chỉ xem - Không chỉnh sửa)\n'
        'Chia sẻ bởi: $ownerName\n'
        '• Xem trực tiếp trên Web: $url\n'
        '• Hoặc nhập mã trong App FitApp: $shareCode';
  }

  /// Tìm mã chia sẻ hiện có của học viên (nếu chủ sở hữu đã từng tạo).
  Future<SharedProfileBundle?> findExistingShareForClient({
    required String ownerPtId,
    required String clientId,
  }) async {
    try {
      final snap = await _db
          .collection(_collectionName)
          .where('ownerPtId', isEqualTo: ownerPtId)
          .where('clientId', isEqualTo: clientId)
          .limit(1)
          .get(const GetOptions(source: Source.serverAndCache))
          .timeout(const Duration(seconds: 6));
      if (snap.docs.isEmpty) return null;
      return SharedProfileBundle.fromFirestore(snap.docs.first);
    } catch (_) {
      return null;
    }
  }

  /// Tạo mới hoặc cập nhật (đồng bộ) snapshot hồ sơ chia sẻ ở chế độ Chỉ xem.
  Future<SharedProfileBundle> createOrUpdateShare({
    required Client client,
    required String ownerPtId,
    required String ownerName,
    required FirestoreService firestore,
    String? existingShareCode,
    DateTime? existingCreatedAt,
  }) async {
    const programId = 'program_strength_phase3';
    final results = await Future.wait([
      firestore.getOrFetchSessions(client.id, programId),
      firestore.refreshBiometrics(client.id),
      firestore.getMealPlan(client.id, 'default_plan'),
    ]);

    final sessions = List.of(results[0] as dynamic);
    final bioList = results[1] as List<Biometrics>;
    final mealPlan = results[2] as dynamic;

    final shareCode = existingShareCode ?? await _allocateUniqueShareCode();
    final now = DateTime.now();

    final bundle = SharedProfileBundle(
      shareCode: shareCode,
      clientId: client.id,
      ownerPtId: ownerPtId,
      ownerName: ownerName.trim().isNotEmpty ? ownerName.trim() : 'Huấn luyện viên PT',
      isActive: true,
      createdAt: existingCreatedAt ?? now,
      updatedAt: now,
      client: client,
      sessions: sessions.cast(),
      biometrics: bioList,
      mealPlan: mealPlan,
      totalOriginalSessions: sessions.length,
    );

    await _db
        .collection(_collectionName)
        .doc(shareCode)
        .set(bundle.toFirestoreMap());

    return bundle;
  }

  Future<String> _allocateUniqueShareCode() async {
    for (int i = 0; i < 4; i++) {
      final candidate = generateShareCode();
      try {
        final doc = await _db.collection(_collectionName).doc(candidate).get();
        if (!doc.exists) return candidate;
      } catch (_) {
        return candidate;
      }
    }
    return generateShareCode();
  }

  /// Bật / Tạm ngưng quyền truy cập qua mã chia sẻ.
  Future<void> setShareActive({
    required String shareCode,
    required bool isActive,
  }) async {
    await _db.collection(_collectionName).doc(shareCode).update({
      'isActive': isActive,
      'updatedAt': Timestamp.fromDate(DateTime.now()),
    });
  }

  /// Thu hồi và xóa vĩnh viễn link/mã chia sẻ.
  Future<void> deleteShare(String shareCode) async {
    await _db.collection(_collectionName).doc(shareCode).delete();
  }

  /// Tải hồ sơ được chia sẻ theo mã hoặc link. Trả về null nếu không tồn tại hoặc đã bị tắt.
  Future<SharedProfileBundle?> fetchSharedProfileByCode(String rawInput) async {
    final code = extractShareCode(rawInput);
    if (code == null) return null;

    final doc = await _db
        .collection(_collectionName)
        .doc(code)
        .get(const GetOptions(source: Source.serverAndCache))
        .timeout(const Duration(seconds: 8));

    if (!doc.exists) return null;
    final bundle = SharedProfileBundle.fromFirestore(doc);
    if (!bundle.isActive) return null;
    return bundle;
  }

  // =========================================================================
  // LƯU DANH SÁCH HỒ SƠ ĐƯỢC CHIA SẺ TRÊN MÁY NGƯỜI XEM (LOCAL BOOKMARK)
  // =========================================================================

  Future<List<SavedSharedProfileRef>> loadSavedShares(String viewerId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$_savedPrefsPrefix$viewerId');
      if (raw == null || raw.isEmpty) return [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return decoded
          .whereType<Map>()
          .map((m) => SavedSharedProfileRef.fromJson(Map<String, dynamic>.from(m)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveSharedRef(String viewerId, SharedProfileBundle bundle) async {
    try {
      final list = await loadSavedShares(viewerId);
      list.removeWhere((item) => item.shareCode == bundle.shareCode);
      list.insert(
        0,
        SavedSharedProfileRef(
          shareCode: bundle.shareCode,
          clientName: bundle.client.fullName,
          ownerName: bundle.ownerName,
          primaryGoal: bundle.client.primaryGoal,
          savedAt: DateTime.now(),
        ),
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        '$_savedPrefsPrefix$viewerId',
        jsonEncode(list.map((e) => e.toJson()).toList()),
      );
    } catch (_) {}
  }

  Future<void> removeSavedShare(String viewerId, String shareCode) async {
    try {
      final list = await loadSavedShares(viewerId);
      list.removeWhere((item) => item.shareCode == shareCode);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        '$_savedPrefsPrefix$viewerId',
        jsonEncode(list.map((e) => e.toJson()).toList()),
      );
    } catch (_) {}
  }
}
