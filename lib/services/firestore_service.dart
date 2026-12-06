import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/client.dart';
import '../models/biometrics.dart';
import '../models/meal_plan.dart';
import '../models/program.dart';
import '../models/workout_session.dart';
import '../models/exercise.dart';
import '../core/utils/exercise_classifier.dart';
import '../core/utils/workout_session_helper.dart';
import 'sync_service.dart';

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  FirestoreService() {
    SyncService.instance.registerReconnectCallback(() async {
      final ptId = _cachedClients.isNotEmpty ? _cachedClients.first.ptId : 'pt_demo_01';
      await refreshAndSyncAll(ptId: ptId);
    });
  }

  // =========================================================================
  // BỘ ĐỆM NỘI BỘ (OFFLINE-FIRST LOCAL CACHE)
  // Đảm bảo dữ liệu học viên luôn được lưu và hiển thị tức thì 100%
  // =========================================================================
  static final List<Client> _cachedClients = [];

  static final Map<String, List<Biometrics>> _cachedBiometrics = {};
  static final Map<String, Set<String>> _deletedBiometricsIds = {};
  static const String _bioBackupKeyPrefix = 'fitapp_bio_history_v1_';
  static const String _bioDeletedKeyPrefix = 'fitapp_bio_deleted_v1_';
  static final Map<String, List<WorkoutSession>> _clientSessionsCache = {};
  static final Map<String, List<WorkoutSession>> _archivedSessions = {};
  static final Map<String, MealPlan> _cachedMealPlans = {};
  static final Map<String, String> _sessionToClientId = {};
  static final StreamController<List<Client>> _clientsController = StreamController<List<Client>>.broadcast();
  static final StreamController<String> _biometricsChangeController = StreamController<String>.broadcast();
  Stream<String> get biometricsChangeStream => _biometricsChangeController.stream;
  static final StreamController<String> _mealPlanChangeController = StreamController<String>.broadcast();
  Stream<String> get mealPlanChangeStream => _mealPlanChangeController.stream;

  // Quản lý listener để tránh tạo trùng lặp nhiều kết nối ngầm gây giật lag
  static final Map<String, StreamSubscription> _activeClientsSubs = {};
  static final Map<String, StreamSubscription> _activeSessionsSubs = {};
  static final Map<String, StreamSubscription> _activeBiometricsSubs = {};
  static StreamSubscription? _activeExercisesSub;
  static bool _hasPurgedSamples = false;

  static List<Client> _getCachedClientsList(String ptId) {
    // Đảm bảo loại bỏ hoàn toàn các sample data cũ nếu còn trong memory
    _cachedClients.removeWhere((c) =>
        c.id.startsWith('client_tuan') ||
        c.id.startsWith('client_hang') ||
        c.fullName == 'Tuấn Akigai' ||
        c.fullName == 'Trần Minh Hằng');

    final result = _cachedClients
        .where((c) => c.ptId == ptId || ptId == 'pt_demo_01' || c.ptId == 'pt_demo_01')
        .toList();
    result.sort((a, b) => b.startDate.compareTo(a.startDate));
    return result;
  }

  static void _notifyClientsUpdated(String ptId) {
    if (!_clientsController.isClosed) {
      _clientsController.add(_getCachedClientsList(ptId));
    }
  }

  static void _notifyBiometricsUpdated(String clientId) {
    if (!_biometricsChangeController.isClosed) {
      _biometricsChangeController.add(clientId);
    }
  }

  void _purgeSampleClientFromFirestore(String clientId) async {
    if (_hasPurgedSamples) return;
    _hasPurgedSamples = true;
    try {
      final clientRef = _db.collection('clients').doc(clientId);
      await clientRef.delete();
      final biometricsSnap = await clientRef.collection('biometrics').get();
      for (final doc in biometricsSnap.docs) {
        await doc.reference.delete();
      }
      final programsSnap = await clientRef.collection('programs').get();
      for (final doc in programsSnap.docs) {
        final sessionsSnap = await doc.reference.collection('sessions').get();
        for (final sDoc in sessionsSnap.docs) {
          await sDoc.reference.delete();
        }
        await doc.reference.delete();
      }
    } catch (_) {}
  }

  // ==========================================
  // 1. CLIENTS (HỌC VIÊN CỦA PT)
  // ==========================================
  Stream<List<Client>> getClientsStream(String ptId) {
    _purgeSampleClientFromFirestore('client_tuan_01');

    // 1. Lắng nghe Firestore nền để đồng bộ (chỉ gắn 1 listener duy nhất cho mỗi ptId)
    if (!_activeClientsSubs.containsKey(ptId)) {
      try {
        final query = (ptId == 'pt_demo_01')
            ? _db.collection('clients')
            : _db.collection('clients').where('ptId', isEqualTo: ptId);

        final sub = query.snapshots(includeMetadataChanges: true).listen((snap) {
          SyncService.instance.updateFirestoreWriteStatus(
            hasPendingWrites: snap.metadata.hasPendingWrites,
            isFromCache: snap.metadata.isFromCache,
          );
          final firestoreList = snap.docs
              .map((doc) => Client.fromFirestore(doc))
              .where((c) =>
                  !c.id.startsWith('client_tuan') &&
                  !c.id.startsWith('client_hang') &&
                  c.fullName != 'Tuấn Akigai' &&
                  c.fullName != 'Trần Minh Hằng')
              .toList();

          // Hợp nhất dữ liệu Firestore với cache
          for (final c in firestoreList) {
            final idx = _cachedClients.indexWhere((x) => x.id == c.id);
            if (idx >= 0) {
              _cachedClients[idx] = c;
            } else {
              _cachedClients.add(c);
            }
          }

          // Loại bỏ khỏi cache những client đã bị xoá trên Firestore
          final firestoreIds = firestoreList.map((d) => d.id).toSet();
          _cachedClients.removeWhere((c) =>
              (c.ptId == ptId || ptId == 'pt_demo_01') &&
              !firestoreIds.contains(c.id));

          _notifyClientsUpdated(ptId);
        }, onError: (error) {
          print('Firestore getClientsStream Notice: $error');
        });
        _activeClientsSubs[ptId] = sub;
      } catch (e) {
        print('Firestore error: $e');
      }
    }

    // 2. Trả về stream đa tầng: phát ngay lập tức danh sách cache hiện tại, sau đó nhận mọi biến động
    return Stream<List<Client>>.multi((controller) {
      controller.add(_getCachedClientsList(ptId));
      final sub = _clientsController.stream.listen((list) {
        controller.add(list);
      });
      controller.onCancel = () => sub.cancel();
    });
  }

  Future<void> addClient(Client client) async {
    // 1. Lưu ngay vào bộ đệm nội bộ để hiển thị ngay lập tức
    final existingIndex = _cachedClients.indexWhere((c) => c.id == client.id);
    if (existingIndex >= 0) {
      _cachedClients[existingIndex] = client;
    } else {
      _cachedClients.insert(0, client);
    }
    _notifyClientsUpdated(client.ptId);

    // 2. Thử lưu lên Firestore
    try {
      await _db.collection('clients').doc(client.id).set(client.toMap());
    } catch (e) {
      print('Lưu Firestore background notice (Dữ liệu đã được lưu trong local cache): $e');
    }
  }

  Future<void> updateClient(Client client) async {
    final idx = _cachedClients.indexWhere((c) => c.id == client.id);
    if (idx >= 0) {
      _cachedClients[idx] = client;
    }
    _notifyClientsUpdated(client.ptId);
    try {
      await _db.collection('clients').doc(client.id).update(client.toMap());
    } catch (e) {
      print('Cập nhật Firestore notice: $e');
    }
  }

  Future<void> deleteClient(String clientId) async {
    final idx = _cachedClients.indexWhere((c) => c.id == clientId);
    String ptId = 'pt_demo_01';
    if (idx >= 0) {
      ptId = _cachedClients[idx].ptId;
      _cachedClients.removeAt(idx);
    }
    _cachedBiometrics.remove(clientId);
    _cachedMealPlans.removeWhere((k, _) => k.startsWith('$clientId/'));
    _clientSessionsCache.removeWhere((k, _) => k.startsWith('$clientId/'));
    _archivedSessions.remove(clientId);
    _sessionToClientId.removeWhere((_, cid) => cid == clientId);
    _notifyClientsUpdated(ptId);

    try {
      final clientRef = _db.collection('clients').doc(clientId);
      await clientRef.delete();

      // Dọn dẹp subcollections ngầm nếu có dữ liệu liên quan
      try {
        final biometricsSnap = await clientRef.collection('biometrics').get();
        final batch = _db.batch();
        for (final doc in biometricsSnap.docs) {
          batch.delete(doc.reference);
        }
        final mealPlansSnap = await clientRef.collection('meal_plans').get();
        for (final doc in mealPlansSnap.docs) {
          batch.delete(doc.reference);
        }
        final programsSnap = await clientRef.collection('programs').get();
        for (final doc in programsSnap.docs) {
          batch.delete(doc.reference);
        }
        await batch.commit();
      } catch (_) {}
    } catch (e) {
      print('Xoá Firestore notice: $e');
    }
  }

  // ==========================================
  // 2. BIOMETRICS & INBODY
  // ==========================================
  Future<Set<String>> _loadDeletedBiometricsIds(String clientId) async {
    final cached = _deletedBiometricsIds[clientId];
    if (cached != null) return cached;
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList('$_bioDeletedKeyPrefix$clientId') ?? const <String>[];
      final set = list.toSet();
      _deletedBiometricsIds[clientId] = set;
      return set;
    } catch (_) {
      return _deletedBiometricsIds.putIfAbsent(clientId, () => <String>{});
    }
  }

  Future<void> _saveDeletedBiometricsIds(String clientId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final set = _deletedBiometricsIds[clientId] ?? const <String>{};
      await prefs.setStringList('$_bioDeletedKeyPrefix$clientId', set.toList());
    } catch (_) {}
  }

  Future<List<Biometrics>> _loadLocalBiometricsBackup(String clientId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$_bioBackupKeyPrefix$clientId');
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final deletedIds = await _loadDeletedBiometricsIds(clientId);
      final list = decoded
          .whereType<Map>()
          .map((e) => Biometrics.fromLocalJson(Map<String, dynamic>.from(e)))
          .where((b) => b.id.isNotEmpty && !deletedIds.contains(b.id))
          .toList();
      list.sort((a, b) {
        final c = b.date.compareTo(a.date);
        return c != 0 ? c : b.id.compareTo(a.id);
      });
      return list;
    } catch (_) {
      return const [];
    }
  }

  Future<void> _saveLocalBiometricsBackup(
    String clientId,
    List<Biometrics> list,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(list.map((b) => b.toLocalJson()).toList());
      await prefs.setString('$_bioBackupKeyPrefix$clientId', encoded);
    } catch (_) {}
  }

  List<Biometrics> _mergeBiometricsLists(
    String clientId,
    List<Biometrics> remoteList,
    List<Biometrics> localList,
  ) {
    final deletedIds = _deletedBiometricsIds[clientId] ?? const <String>{};
    final byId = <String, Biometrics>{};
    for (final b in localList) {
      if (b.id.isNotEmpty && !deletedIds.contains(b.id)) {
        byId[b.id] = b;
      }
    }
    for (final b in remoteList) {
      if (b.id.isNotEmpty && !deletedIds.contains(b.id)) {
        byId.putIfAbsent(b.id, () => b);
      }
    }
    final merged = byId.values.toList()
      ..sort((a, b) {
        final c = b.date.compareTo(a.date);
        return c != 0 ? c : b.id.compareTo(a.id);
      });
    return merged;
  }

  Stream<List<Biometrics>> getBiometricsStream(String clientId) {
    if ((_cachedBiometrics[clientId] ?? const []).isEmpty) {
      unawaited(() async {
        final backup = await _loadLocalBiometricsBackup(clientId);
        if (backup.isNotEmpty) {
          final merged = _mergeBiometricsLists(
            clientId,
            _cachedBiometrics[clientId] ?? const [],
            backup,
          );
          _cachedBiometrics[clientId] = merged;
          _notifyBiometricsUpdated(clientId);
        }
      }());
    }

    if (!_activeBiometricsSubs.containsKey(clientId)) {
      try {
        final sub = _db
            .collection('clients')
            .doc(clientId)
            .collection('biometrics')
            .snapshots(includeMetadataChanges: true)
            .listen((snap) async {
              SyncService.instance.updateFirestoreWriteStatus(
                hasPendingWrites: snap.metadata.hasPendingWrites,
                isFromCache: snap.metadata.isFromCache,
              );
              await _loadDeletedBiometricsIds(clientId);
              final remoteList =
                  snap.docs.map((doc) => Biometrics.fromFirestore(doc)).toList();
              final remoteIds = remoteList.map((b) => b.id).toSet();
              final existingLocal = _cachedBiometrics[clientId] ??
                  await _loadLocalBiometricsBackup(clientId);
              final merged =
                  _mergeBiometricsLists(clientId, remoteList, existingLocal);

              _cachedBiometrics[clientId] = merged;
              _notifyBiometricsUpdated(clientId);
              unawaited(_saveLocalBiometricsBackup(clientId, merged));

              // Backfill ngầm các mốc lịch sử mới thêm cục bộ nhưng chưa kịp lên Firestore
              if (!snap.metadata.isFromCache) {
                for (final b in merged) {
                  if (!remoteIds.contains(b.id)) {
                    unawaited(
                      _db
                          .collection('clients')
                          .doc(clientId)
                          .collection('biometrics')
                          .doc(b.id)
                          .set(b.toMap())
                          .catchError((_) {}),
                    );
                  }
                }
              }
            }, onError: (e) {
              print('Firestore biometrics stream notice: $e');
            });
        _activeBiometricsSubs[clientId] = sub;
      } catch (_) {}
    }

    return Stream<List<Biometrics>>.multi((controller) {
      final current = List<Biometrics>.from(_cachedBiometrics[clientId] ?? []);
      current.sort((a, b) {
        final c = b.date.compareTo(a.date);
        return c != 0 ? c : b.id.compareTo(a.id);
      });
      controller.add(current);

      final sub = _biometricsChangeController.stream
          .where((id) => id == clientId)
          .listen((_) {
        final updated = List<Biometrics>.from(_cachedBiometrics[clientId] ?? []);
        updated.sort((a, b) {
          final c = b.date.compareTo(a.date);
          return c != 0 ? c : b.id.compareTo(a.id);
        });
        controller.add(updated);
      });
      controller.onCancel = () => sub.cancel();
    });
  }

  Future<void> addBiometrics(String clientId, Biometrics biometrics) async {
    _deletedBiometricsIds[clientId]?.remove(biometrics.id);
    unawaited(_saveDeletedBiometricsIds(clientId));

    final list = _cachedBiometrics.putIfAbsent(clientId, () => []);
    list.removeWhere((b) => b.id == biometrics.id);
    list.add(biometrics);
    list.sort((a, b) {
      final c = b.date.compareTo(a.date);
      return c != 0 ? c : b.id.compareTo(a.id);
    });
    _notifyBiometricsUpdated(clientId);
    await _saveLocalBiometricsBackup(clientId, list);

    try {
      await _db
          .collection('clients')
          .doc(clientId)
          .collection('biometrics')
          .doc(biometrics.id)
          .set(biometrics.toMap());
    } catch (e) {
      print('Lưu Biometrics Firestore notice: $e');
    }

    if (list.isNotEmpty) {
      await updateClientWeight(clientId, list.first.weight);
    }
  }

  /// Cập nhật một bản ghi cân nặng / InBody đã có và đồng bộ cân nặng mới nhất lên Client
  Future<void> updateBiometrics(String clientId, Biometrics biometrics) async {
    _deletedBiometricsIds[clientId]?.remove(biometrics.id);
    unawaited(_saveDeletedBiometricsIds(clientId));

    final list = _cachedBiometrics.putIfAbsent(clientId, () => []);
    final idx = list.indexWhere((b) => b.id == biometrics.id);
    if (idx != -1) {
      list[idx] = biometrics;
    } else {
      list.add(biometrics);
    }
    list.sort((a, b) {
      final c = b.date.compareTo(a.date);
      return c != 0 ? c : b.id.compareTo(a.id);
    });
    _notifyBiometricsUpdated(clientId);
    await _saveLocalBiometricsBackup(clientId, list);

    try {
      await _db
          .collection('clients')
          .doc(clientId)
          .collection('biometrics')
          .doc(biometrics.id)
          .set(biometrics.toMap());
    } catch (e) {
      print('Cập nhật Biometrics Firestore notice: $e');
    }

    if (list.isNotEmpty) {
      await updateClientWeight(clientId, list.first.weight);
    }
  }

  /// Cập nhật cân nặng mới nhất cho học viên
  Future<void> updateClientWeight(String clientId, double newWeight) async {
    final clientIdx = _cachedClients.indexWhere((c) => c.id == clientId);
    if (clientIdx != -1) {
      final old = _cachedClients[clientIdx];
      _cachedClients[clientIdx] = Client(
        id: old.id,
        ptId: old.ptId,
        fullName: old.fullName,
        gender: old.gender,
        birthYear: old.birthYear,
        height: old.height,
        weight: newWeight,
        primaryGoal: old.primaryGoal,
        startDate: old.startDate,
        endDate: old.endDate,
        phone: old.phone,
        notes: old.notes,
        status: old.status,
        cycleNumber: old.cycleNumber,
        finishedDate: old.finishedDate,
      );
      _notifyClientsUpdated(old.ptId);
    }
    try {
      await _db.collection('clients').doc(clientId).update({'weight': newWeight});
    } catch (e) {
      print('Update client weight notice: $e');
    }
  }

  /// Xoá bản ghi đo InBody và đồng bộ lại cân nặng mới nhất nếu còn bản ghi
  Future<void> deleteBiometrics(String clientId, String bioId) async {
    await _loadDeletedBiometricsIds(clientId);
    _deletedBiometricsIds.putIfAbsent(clientId, () => <String>{}).add(bioId);
    await _saveDeletedBiometricsIds(clientId);

    if (_cachedBiometrics.containsKey(clientId)) {
      final list = _cachedBiometrics[clientId]!;
      list.removeWhere((b) => b.id == bioId);
      list.sort((a, b) {
        final c = b.date.compareTo(a.date);
        return c != 0 ? c : b.id.compareTo(a.id);
      });
      _notifyBiometricsUpdated(clientId);
      await _saveLocalBiometricsBackup(clientId, list);
      if (list.isNotEmpty) {
        await updateClientWeight(clientId, list.first.weight);
      }
    }
    try {
      await _db
          .collection('clients')
          .doc(clientId)
          .collection('biometrics')
          .doc(bioId)
          .delete();
    } catch (e) {
      print('Delete biometrics notice: $e');
    }
  }

  /// Lấy toàn bộ lịch sử cân nặng / InBody đã cache (mới nhất trước)
  List<Biometrics> getCachedBiometricsHistory(String clientId) {
    final list = _cachedBiometrics[clientId];
    if (list == null || list.isEmpty) return const [];
    return List<Biometrics>.from(list)..sort((a, b) => b.date.compareTo(a.date));
  }

  /// Lấy số đo InBody mới nhất của học viên từ cache
  Biometrics? getLatestBiometrics(String clientId) {
    final list = _cachedBiometrics[clientId];
    if (list == null || list.isEmpty) return null;
    final sorted = List<Biometrics>.from(list)..sort((a, b) => b.date.compareTo(a.date));
    return sorted.first;
  }

  // ==========================================
  // 3. MEAL PLANS
  // ==========================================
  Future<MealPlan?> getMealPlan(String clientId, String planId) async {
    final cacheKey = '$clientId/$planId';
    if (_cachedMealPlans.containsKey(cacheKey)) {
      return _cachedMealPlans[cacheKey];
    }
    try {
      DocumentSnapshot<Map<String, dynamic>> doc;
      try {
        doc = await _db
            .collection('clients')
            .doc(clientId)
            .collection('meal_plans')
            .doc(planId)
            .get(const GetOptions(source: Source.serverAndCache))
            .timeout(const Duration(seconds: 3));
      } catch (_) {
        doc = await _db
            .collection('clients')
            .doc(clientId)
            .collection('meal_plans')
            .doc(planId)
            .get(const GetOptions(source: Source.cache));
      }
      if (!doc.exists) return null;
      final plan = MealPlan.fromFirestore(doc);
      _cachedMealPlans[cacheKey] = plan;
      return plan;
    } catch (e) {
      return _cachedMealPlans[cacheKey];
    }
  }

  Future<void> saveMealPlan(String clientId, MealPlan mealPlan) async {
    final cacheKey = '$clientId/${mealPlan.id}';
    _cachedMealPlans[cacheKey] = mealPlan;
    if (!_mealPlanChangeController.isClosed) {
      _mealPlanChangeController.add(clientId);
    }
    try {
      await _db
          .collection('clients')
          .doc(clientId)
          .collection('meal_plans')
          .doc(mealPlan.id)
          .set(mealPlan.toMap());
    } catch (e) {
      // Ignored
    }
  }

  // ==========================================
  // 4. PROGRAMS & SESSIONS (GIÁO ÁN & BUỔI TẬP)
  // ==========================================
  Stream<List<Program>> getProgramsStream(String clientId) {
    return _db
        .collection('clients')
        .doc(clientId)
        .collection('programs')
        .snapshots(includeMetadataChanges: true)
        .map((snap) => snap.docs.map((doc) => Program.fromFirestore(doc)).toList())
        .handleError((_) => <Program>[]);
  }

  static final StreamController<String> _sessionsChangeController = StreamController<String>.broadcast();
  Stream<String> get sessionsChangeStream => _sessionsChangeController.stream;

  static List<WorkoutSession> _getAllClientSessionsCombined(
    String clientId,
    String programId,
  ) {
    final archived = _archivedSessions[clientId] ?? const <WorkoutSession>[];
    final active = _clientSessionsCache['$clientId/$programId'] ?? const <WorkoutSession>[];
    final combined = [...archived, ...active];
    combined.sort((a, b) {
      final w = a.weekNumber.compareTo(b.weekNumber);
      return w != 0 ? w : a.sessionNumber.compareTo(b.sessionNumber);
    });
    return combined;
  }

  List<WorkoutSession> getCachedClientSessions(String clientId, String programId) {
    return _getAllClientSessionsCombined(clientId, programId);
  }

  /// Trả về danh sách buổi tập trong chu kỳ hiện tại của học viên (không bao gồm archive),
  /// đã sắp xếp theo `weekNumber` và `sessionNumber`.
  List<WorkoutSession> getActiveProgramCachedSessions(String clientId, String programId) {
    return _getCachedClientSessionsSorted(clientId, programId);
  }

  static List<WorkoutSession> _getCachedClientSessionsSorted(String clientId, String programId) {
    final clientKey = '$clientId/$programId';
    final source = List<WorkoutSession>.from(_clientSessionsCache[clientKey] ?? const []);
    source.sort((a, b) {
      final w = a.weekNumber.compareTo(b.weekNumber);
      return w != 0 ? w : a.sessionNumber.compareTo(b.sessionNumber);
    });
    return source;
  }

  static void _notifySessionsUpdated(String clientId, String programId) {
    if (!_sessionsChangeController.isClosed) {
      _sessionsChangeController.add('$clientId/$programId');
    }
  }

  Stream<List<WorkoutSession>> getSessionsStream(String clientId, String programId) {
    final subKey = '$clientId/$programId';
    if (!_activeSessionsSubs.containsKey(subKey)) {
      try {
        final sub = _db
            .collection('clients')
            .doc(clientId)
            .collection('programs')
            .doc(programId)
            .collection('sessions')
            .snapshots(includeMetadataChanges: true)
            .listen((snap) {
              SyncService.instance.updateFirestoreWriteStatus(
                hasPendingWrites: snap.metadata.hasPendingWrites,
                isFromCache: snap.metadata.isFromCache,
              );
              final list = snap.docs.map((doc) => WorkoutSession.fromFirestore(doc)).toList();
              for (final s in list) {
                _sessionToClientId[s.id] = clientId;
              }
              _clientSessionsCache[subKey] = list;
              _notifySessionsUpdated(clientId, programId);
            }, onError: (e) {
              print('Firestore getSessionsStream notice: $e');
            });
        _activeSessionsSubs[subKey] = sub;
      } catch (e) {
        print('Firestore error: $e');
      }
    }

    return Stream<List<WorkoutSession>>.multi((controller) {
      controller.add(_getCachedClientSessionsSorted(clientId, programId));
      final sub = _sessionsChangeController.stream
          .where((key) => key == subKey)
          .listen((_) {
        controller.add(_getCachedClientSessionsSorted(clientId, programId));
      });
      controller.onCancel = () => sub.cancel();
    });
  }

  Future<void> updateSession(
    String clientId,
    String programId,
    WorkoutSession session,
  ) async {
    session.recalculateVolume();
    _sessionToClientId[session.id] = clientId;
    final clientKey = '$clientId/$programId';
    _clientSessionsCache.putIfAbsent(clientKey, () => []);
    final cIdx = _clientSessionsCache[clientKey]!.indexWhere((s) => s.id == session.id);
    if (cIdx >= 0) {
      _clientSessionsCache[clientKey]![cIdx] = session;
    } else {
      _clientSessionsCache[clientKey]!.add(session);
    }
    _notifySessionsUpdated(clientId, programId);

    try {
      await _db
          .collection('clients')
          .doc(clientId)
          .collection('programs')
          .doc(programId)
          .collection('sessions')
          .doc(session.id)
          .set(session.toMap(), SetOptions(merge: true));
    } catch (e) {
      print('Update session notice: $e');
    }
  }

  static WorkoutSession? _getActiveSessionFromCache(
    String clientId, [
    String? programId,
  ]) {
    if (programId != null) {
      final candidates = _clientSessionsCache['$clientId/$programId'] ?? const <WorkoutSession>[];
      return WorkoutSessionHelper.findActiveSession(candidates);
    }

    final List<WorkoutSession> candidates = [];
    final prefix = '$clientId/';
    for (final entry in _clientSessionsCache.entries) {
      if (entry.key.startsWith(prefix)) {
        candidates.addAll(entry.value);
      }
    }
    return WorkoutSessionHelper.findActiveSession(candidates);
  }

  /// Tìm buổi tập đang diễn ra (in_progress) của học viên trong giáo án (cô lập theo clientId)
  WorkoutSession? getActiveSession(String clientId, [String? programId]) {
    return _getActiveSessionFromCache(clientId, programId);
  }

  /// Trả về tất cả học viên (chưa kết thúc) đang có buổi tập `inProgress`,
  /// sắp xếp theo `startTime` giảm dần.
  List<({Client client, WorkoutSession session})> getAllActiveClientSessions(
    List<Client> clients, {
    String programId = 'program_strength_phase3',
  }) {
    final List<({Client client, WorkoutSession session})> activeList = [];
    for (final client in clients) {
      if (client.isFinished) continue;
      final session = getActiveSession(client.id, programId);
      if (session != null) {
        activeList.add((client: client, session: session));
      }
    }
    activeList.sort((a, b) {
      final aStart = a.session.startTime ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bStart = b.session.startTime ?? DateTime.fromMillisecondsSinceEpoch(0);
      return bStart.compareTo(aStart);
    });
    return activeList;
  }

  @visibleForTesting
  static void seedClientSessionsCacheForTesting(
    String clientId,
    String programId,
    List<WorkoutSession> sessions,
  ) {
    _clientSessionsCache['$clientId/$programId'] = List<WorkoutSession>.from(sessions);
  }

  @visibleForTesting
  static void clearSessionsCacheForTesting() {
    _clientSessionsCache.clear();
    _sessionToClientId.clear();
    _archivedSessions.clear();
  }

  @visibleForTesting
  static WorkoutSession? getActiveSessionFromCacheForTesting(
    String clientId, [
    String? programId,
  ]) {
    return _getActiveSessionFromCache(clientId, programId);
  }

  @visibleForTesting
  static List<WorkoutSession> getActiveProgramCachedSessionsForTesting(
    String clientId,
    String programId,
  ) {
    return _getCachedClientSessionsSorted(clientId, programId);
  }

  @visibleForTesting
  static List<WorkoutSession> getAllClientSessionsForTesting(
    String clientId,
    String programId,
  ) {
    return _getAllClientSessionsCombined(clientId, programId);
  }

  @visibleForTesting
  static List<({String clientId, WorkoutSession session})>
      getAllClientTaggedSessionsForTesting() {
    return _getAllClientTaggedSessionsAcrossAllClients();
  }

  /// Khôi phục buổi tập về trạng thái Chưa tập (Pending), bỏ tick toàn bộ set đã tập
  Future<void> resetSession(
    String clientId,
    String programId,
    WorkoutSession session,
  ) async {
    session.status = SessionStatus.pending;
    session.durationSeconds = 0;
    session.startTime = null;
    session.endTime = null;
    for (final ex in session.exercises) {
      for (final st in ex.sets) {
        st.isCompleted = false;
      }
    }
    session.recalculateVolume();
    await updateSession(clientId, programId, session);
  }

  Future<void> deleteSession(
    String clientId,
    String programId,
    String sessionId,
  ) async {
    _clientSessionsCache['$clientId/$programId']?.removeWhere((s) => s.id == sessionId);
    _notifySessionsUpdated(clientId, programId);

    try {
      await _db
          .collection('clients')
          .doc(clientId)
          .collection('programs')
          .doc(programId)
          .collection('sessions')
          .doc(sessionId)
          .delete();
    } catch (e) {
      print('Xoá session Firestore notice: $e');
    }
  }

  /// Lưu danh sách nhiều buổi tập cùng lúc (áp dụng cho Giáo án mẫu hoặc Nhân bản tuần)
  Future<void> saveBatchSessions(
    String clientId,
    String programId,
    List<WorkoutSession> sessions,
  ) async {
    if (sessions.isEmpty) return;

    final clientKey = '$clientId/$programId';
    _clientSessionsCache.putIfAbsent(clientKey, () => []);
    for (final session in sessions) {
      session.recalculateVolume();
      _sessionToClientId[session.id] = clientId;
      final cIdx = _clientSessionsCache[clientKey]!.indexWhere((s) => s.id == session.id);
      if (cIdx >= 0) {
        _clientSessionsCache[clientKey]![cIdx] = session;
      } else {
        _clientSessionsCache[clientKey]!.add(session);
      }
    }
    // Phát thông báo cập nhật UI duy nhất 1 lần thay vì phát N lần
    _notifySessionsUpdated(clientId, programId);
    learnAndRegisterExercisesFromSessions(sessions);

    // Ghi batch Firestore theo từng chunk 400 documents
    try {
      final sessionsRef = _db
          .collection('clients')
          .doc(clientId)
          .collection('programs')
          .doc(programId)
          .collection('sessions');

      for (var i = 0; i < sessions.length; i += 400) {
        final end = (i + 400 < sessions.length) ? i + 400 : sessions.length;
        final chunk = sessions.sublist(i, end);
        final batch = _db.batch();
        for (final s in chunk) {
          batch.set(sessionsRef.doc(s.id), s.toMap(), SetOptions(merge: true));
        }
        await batch.commit();
      }
    } catch (e) {
      print('Batch save sessions notice: $e');
    }
  }

  /// Thay thế toàn bộ danh sách buổi tập của giáo án (khi áp dụng giáo án mẫu mới)
  Future<void> replaceProgramSessions(
    String clientId,
    String programId,
    List<WorkoutSession> sessions,
  ) async {
    for (final s in sessions) {
      s.recalculateVolume();
      _sessionToClientId[s.id] = clientId;
    }
    _clientSessionsCache['$clientId/$programId'] = List<WorkoutSession>.from(sessions);
    _notifySessionsUpdated(clientId, programId);
    learnAndRegisterExercisesFromSessions(sessions);

    try {
      final sessionsRef = _db
          .collection('clients')
          .doc(clientId)
          .collection('programs')
          .doc(programId)
          .collection('sessions');

      QuerySnapshot<Map<String, dynamic>> existingDocs;
      try {
        existingDocs = await sessionsRef
            .get(const GetOptions(source: Source.serverAndCache))
            .timeout(const Duration(seconds: 3));
      } catch (_) {
        existingDocs = await sessionsRef.get(const GetOptions(source: Source.cache));
      }
      // Xoá các document cũ theo batch tối đa 400
      for (var i = 0; i < existingDocs.docs.length; i += 400) {
        final end = (i + 400 < existingDocs.docs.length) ? i + 400 : existingDocs.docs.length;
        final chunk = existingDocs.docs.sublist(i, end);
        final batch = _db.batch();
        for (final doc in chunk) {
          batch.delete(doc.reference);
        }
        await batch.commit();
      }

      // Thêm các document mới theo batch tối đa 400
      for (var i = 0; i < sessions.length; i += 400) {
        final end = (i + 400 < sessions.length) ? i + 400 : sessions.length;
        final chunk = sessions.sublist(i, end);
        final batch = _db.batch();
        for (final s in chunk) {
          batch.set(sessionsRef.doc(s.id), s.toMap());
        }
        await batch.commit();
      }
    } catch (e) {
      print('Replace program sessions notice: $e');
    }
  }

  /// Lấy danh sách buổi tập đã lưu trong cache
  List<WorkoutSession> getCachedSessions(String programId) {
    final List<WorkoutSession> results = [];
    final suffix = '/$programId';
    for (final entry in _clientSessionsCache.entries) {
      if (entry.key.endsWith(suffix)) {
        results.addAll(entry.value);
      }
    }
    return results;
  }

  /// Lấy hoặc nạp danh sách buổi tập của học viên (ưu tiên cache theo clientId, sau đó Firestore và Archive)
  Future<List<WorkoutSession>> getOrFetchSessions(String clientId, String programId) async {
    final clientKey = '$clientId/$programId';
    final cached = _clientSessionsCache[clientKey];
    if (cached != null && cached.isNotEmpty) {
      return List<WorkoutSession>.from(cached);
    }

    try {
      QuerySnapshot<Map<String, dynamic>> snap;
      try {
        snap = await _db
            .collection('clients')
            .doc(clientId)
            .collection('programs')
            .doc(programId)
            .collection('sessions')
            .get(const GetOptions(source: Source.serverAndCache))
            .timeout(const Duration(seconds: 3));
      } catch (_) {
        snap = await _db
            .collection('clients')
            .doc(clientId)
            .collection('programs')
            .doc(programId)
            .collection('sessions')
            .get(const GetOptions(source: Source.cache));
      }

      if (snap.docs.isNotEmpty) {
        final list = snap.docs.map((doc) => WorkoutSession.fromFirestore(doc)).toList();
        for (final s in list) {
          _sessionToClientId[s.id] = clientId;
        }
        list.sort((a, b) {
          final w = a.weekNumber.compareTo(b.weekNumber);
          return w != 0 ? w : a.sessionNumber.compareTo(b.sessionNumber);
        });
        _clientSessionsCache[clientKey] = list;
        return list;
      }
    } catch (e) {
      print('Fetch sessions notice: $e');
    }

    final archived = _archivedSessions[clientId];
    if (archived != null && archived.isNotEmpty) {
      return List<WorkoutSession>.from(archived);
    }

    return [];
  }

  /// Đánh dấu hoàn thành quá trình tập (Finished) cho học viên
  Future<void> finishTrainingProcess(String clientId) async {
    final idx = _cachedClients.indexWhere((c) => c.id == clientId);
    if (idx >= 0) {
      final client = _cachedClients[idx];
      final updated = client.copyWith(
        status: 'finished',
        finishedDate: DateTime.now(),
      );
      await updateClient(updated);
    }
  }

  /// Bắt đầu chu kỳ tập luyện tiếp theo (Cycle 2, 3...)
  /// Toàn bộ buổi tập cũ được lưu vào kho lưu trữ (archive) để so sánh 1RM và InBody
  Future<void> startNextTrainingCycle(Client client, String programId) async {
    final clientKey = '${client.id}/$programId';
    final currentSessions = List<WorkoutSession>.from(
      _clientSessionsCache[clientKey] ?? const [],
    );
    for (final s in currentSessions) {
      _sessionToClientId[s.id] = client.id;
    }
    _archivedSessions.putIfAbsent(client.id, () => []);
    _archivedSessions[client.id]!.addAll(currentSessions);

    // Làm sạch giáo án hiện tại để bắt đầu chu kỳ mới như ban đầu
    _clientSessionsCache[clientKey] = [];
    _notifySessionsUpdated(client.id, programId);

    final updatedClient = client.copyWith(
      status: 'active',
      cycleNumber: client.cycleNumber + 1,
      startDate: DateTime.now(),
      endDate: DateTime.now().add(const Duration(days: 60)),
      finishedDate: null,
    );
    await updateClient(updatedClient);

    try {
      final archiveProgramRef = _db
          .collection('clients')
          .doc(client.id)
          .collection('programs')
          .doc('${programId}_cycle_${client.cycleNumber}')
          .collection('sessions');
      for (final s in currentSessions) {
        await archiveProgramRef.doc(s.id).set(s.toMap());
      }
      final activeSessionsRef = _db
          .collection('clients')
          .doc(client.id)
          .collection('programs')
          .doc(programId)
          .collection('sessions');
      final activeDocs = await activeSessionsRef.get();
      for (final doc in activeDocs.docs) {
        await doc.reference.delete();
      }
    } catch (e) {
      print('Archive program cycle notice: $e');
    }
  }

  /// Lấy toàn bộ buổi tập của học viên (cả chu kỳ cũ đã lưu trữ lẫn chu kỳ đang tập)
  /// Phục vụ phân tích so sánh Tiến độ 1RM xuyên suốt
  Stream<List<WorkoutSession>> getAllClientSessionsStream(String clientId, String activeProgramId) {
    final clientKey = '$clientId/$activeProgramId';
    List<WorkoutSession> getCombined() {
      return _getAllClientSessionsCombined(clientId, activeProgramId);
    }

    return Stream<List<WorkoutSession>>.multi((controller) {
      controller.add(getCombined());
      final sub = _sessionsChangeController.stream
          .where((key) => key == clientKey)
          .listen((_) {
        controller.add(getCombined());
      });
      controller.onCancel = () => sub.cancel();
    });
  }

  // ==========================================
  // 5. EXERCISE LIBRARY & SEED DATA
  // ==========================================
  static final List<Exercise> _cachedExercises = [];
  static final Set<String> _hiddenExerciseNames = {};
  static StreamSubscription? _blacklistSub;

  static bool _isExerciseHidden(String rawName) {
    final lower = rawName.toLowerCase().trim();
    final canonical = ExerciseClassifier.canonicalExerciseKey(rawName);
    return _hiddenExerciseNames.contains(lower) ||
        (canonical.isNotEmpty && _hiddenExerciseNames.contains(canonical));
  }

  static void _deduplicateCachedExercises() {
    final deduped = ExerciseClassifier.deduplicateExercises(
      _cachedExercises.where((e) => !_isExerciseHidden(e.name)).toList(),
    );
    _cachedExercises
      ..clear()
      ..addAll(deduped);
  }

  static List<Exercise> get cachedExercises =>
      List.unmodifiable(_cachedExercises.where((e) => !_isExerciseHidden(e.name)));
  static final StreamController<List<Exercise>> _exercisesStreamController = StreamController<List<Exercise>>.broadcast();

  static void _notifyExercisesUpdated() {
    if (!_exercisesStreamController.isClosed) {
      final visibleList = _cachedExercises
          .where((e) => !_isExerciseHidden(e.name))
          .toList();
      _exercisesStreamController.add(List.unmodifiable(visibleList));
    }
  }

  void _initExerciseBlacklistListener() {
    if (_blacklistSub != null) return;
    try {
      _blacklistSub = _db
          .collection('system_config')
          .doc('exercise_blacklist')
          .snapshots(includeMetadataChanges: true)
          .listen((doc) {
        if (doc.exists && doc.data() != null) {
          final data = doc.data()!;
          if (data['deleted_names'] is List) {
            final List<dynamic> raw = data['deleted_names'];
            _hiddenExerciseNames.clear();
            for (final name in raw) {
              if (name != null && name.toString().trim().isNotEmpty) {
                final str = name.toString().toLowerCase().trim();
                _hiddenExerciseNames.add(str);
                final canonical = ExerciseClassifier.canonicalExerciseKey(str);
                if (canonical.isNotEmpty) {
                  _hiddenExerciseNames.add(canonical);
                }
              }
            }
            _deduplicateCachedExercises();
            _notifyExercisesUpdated();
          }
        }
      }, onError: (e) {
        print('Exercise blacklist listener notice: $e');
      });
    } catch (e) {
      print('Init exercise blacklist notice: $e');
    }
  }

  Set<String> getHiddenExerciseNames() {
    _initExerciseBlacklistListener();
    return Set.unmodifiable(_hiddenExerciseNames);
  }

  Stream<List<Exercise>> getExercisesStream() {
    _initExerciseBlacklistListener();
    seedExercisesIfNeeded();

    if (_activeExercisesSub == null) {
      try {
        _activeExercisesSub = _db
            .collection('exercise_library')
            .snapshots(includeMetadataChanges: true)
            .listen((snap) {
              SyncService.instance.updateFirestoreWriteStatus(
                hasPendingWrites: snap.metadata.hasPendingWrites,
                isFromCache: snap.metadata.isFromCache,
              );
              final list = snap.docs.map((doc) => Exercise.fromFirestore(doc)).toList();
              if (list.isNotEmpty) {
                for (final ex in list) {
                  if (_isExerciseHidden(ex.name)) {
                    continue;
                  }
                  final canonical = ExerciseClassifier.canonicalExerciseKey(ex.name);
                  final idx = _cachedExercises.indexWhere((x) =>
                      x.id == ex.id ||
                      ExerciseClassifier.canonicalExerciseKey(x.name) == canonical);
                  if (idx >= 0) {
                    _cachedExercises[idx] = ex;
                  } else {
                    _cachedExercises.add(ex);
                  }
                }
              }
              _deduplicateCachedExercises();
              _notifyExercisesUpdated();
            }, onError: (e) {
              print('Firestore getExercisesStream notice: $e');
            });
      } catch (e) {
        print('Firestore error: $e');
      }
    }

    return Stream<List<Exercise>>.multi((controller) {
      final visibleList = _cachedExercises
          .where((e) => !_isExerciseHidden(e.name))
          .toList();
      controller.add(List.unmodifiable(visibleList));
      final sub = _exercisesStreamController.stream.listen((list) {
        controller.add(list);
      });
      controller.onCancel = () => sub.cancel();
    });
  }

  /// Thêm bài tập mới vào thư viện (tự động chuẩn hoá tên & gộp nếu trùng bài tập sẵn có)
  Future<void> addExercise(Exercise exercise) async {
    final cleanedName = ExerciseClassifier.cleanExerciseName(exercise.name);
    final canonicalKey = ExerciseClassifier.canonicalExerciseKey(cleanedName);
    final rawLower = exercise.name.toLowerCase().trim();

    if (_hiddenExerciseNames.contains(rawLower) ||
        _hiddenExerciseNames.contains(canonicalKey)) {
      _hiddenExerciseNames.remove(rawLower);
      _hiddenExerciseNames.remove(canonicalKey);
      try {
        await _db.collection('system_config').doc('exercise_blacklist').set({
          'deleted_names': _hiddenExerciseNames.toList(),
          'updated_at': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      } catch (_) {}
    }

    final existingIdx = _cachedExercises.indexWhere((e) =>
        e.id == exercise.id ||
        ExerciseClassifier.canonicalExerciseKey(e.name) == canonicalKey);

    final resolvedId = existingIdx >= 0 ? _cachedExercises[existingIdx].id : exercise.id;
    final normalizedExercise = Exercise(
      id: resolvedId,
      name: cleanedName,
      vietnameseName: (exercise.vietnameseName != null && exercise.vietnameseName!.trim().isNotEmpty)
          ? exercise.vietnameseName!.trim()
          : ExerciseClassifier.inferVietnameseName(cleanedName),
      primaryMuscle: exercise.primaryMuscle,
      secondaryMuscles: exercise.secondaryMuscles,
      equipment: exercise.equipment,
      category: exercise.category,
    );

    if (existingIdx >= 0) {
      _cachedExercises[existingIdx] = normalizedExercise;
    } else {
      _cachedExercises.insert(0, normalizedExercise);
    }
    _deduplicateCachedExercises();
    _notifyExercisesUpdated();

    try {
      await _db
          .collection('exercise_library')
          .doc(normalizedExercise.id)
          .set(normalizedExercise.toMap(), SetOptions(merge: true));
    } catch (e) {
      print('Lưu Exercise Firestore notice: $e');
    }
  }

  /// Cập nhật thông tin bài tập hiện có trong thư viện
  Future<void> updateExercise(Exercise exercise) async {
    await addExercise(exercise);
  }

  /// Xoá bài tập khỏi thư viện và ghi nhớ danh sách ẩn để không tự tái tạo từ logs cũ
  Future<void> deleteExercise(String exerciseId, {String? exerciseName}) async {
    String? targetName = exerciseName;
    final idx = _cachedExercises.indexWhere((e) => e.id == exerciseId);
    if (idx >= 0) {
      targetName ??= _cachedExercises[idx].name;
      _cachedExercises.removeAt(idx);
    }
    if (targetName != null && targetName.trim().isNotEmpty) {
      _hiddenExerciseNames.add(targetName.toLowerCase().trim());
      final canonical = ExerciseClassifier.canonicalExerciseKey(targetName);
      if (canonical.isNotEmpty) {
        _hiddenExerciseNames.add(canonical);
      }
    }
    _cachedExercises.removeWhere((e) => _isExerciseHidden(e.name));
    _notifyExercisesUpdated();

    try {
      await _db.collection('exercise_library').doc(exerciseId).delete();
      if (_hiddenExerciseNames.isNotEmpty) {
        await _db.collection('system_config').doc('exercise_blacklist').set({
          'deleted_names': _hiddenExerciseNames.toList(),
          'updated_at': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
    } catch (e) {
      print('Xoá Exercise Firestore notice: $e');
    }
  }

  /// Nạp tự động 40 bài tập từ exercises_seed.json vào bộ đệm và Firestore
  Future<int> seedExercisesIfNeeded() async {
    try {
      _initExerciseBlacklistListener();
      if (_cachedExercises.isEmpty) {
        final jsonString = await rootBundle.loadString('exercises_seed.json');
        final List<dynamic> list = json.decode(jsonString);
        for (final item in list) {
          final ex = Exercise.fromMap(item as Map<String, dynamic>);
          if (!_isExerciseHidden(ex.name)) {
            _cachedExercises.add(ex);
          }
        }
        _deduplicateCachedExercises();
        _notifyExercisesUpdated();
      }

      QuerySnapshot<Map<String, dynamic>> existing;
      try {
        existing = await _db
            .collection('exercise_library')
            .limit(1)
            .get(const GetOptions(source: Source.serverAndCache))
            .timeout(const Duration(seconds: 3));
      } catch (_) {
        existing = await _db
            .collection('exercise_library')
            .limit(1)
            .get(const GetOptions(source: Source.cache));
      }
      if (existing.docs.isEmpty) {
        final batch = _db.batch();
        for (final item in _cachedExercises) {
          final docRef = _db.collection('exercise_library').doc(item.id);
          batch.set(docRef, item.toMap());
        }
        await batch.commit();
      }
      return _cachedExercises.length;
    } catch (e) {
      print('Seed exercises notice: $e');
      return _cachedExercises.length;
    }
  }

  static List<({String clientId, WorkoutSession session})>
      _getAllClientTaggedSessionsAcrossAllClients() {
    final List<({String clientId, WorkoutSession session})> all = [];
    final Set<String> seenKeys = {};

    for (final entry in _clientSessionsCache.entries) {
      final slashIdx = entry.key.indexOf('/');
      final clientId = slashIdx > 0 ? entry.key.substring(0, slashIdx) : entry.key;
      for (final s in entry.value) {
        final key = '${entry.key}/${s.id}';
        if (seenKeys.add(key)) {
          all.add((clientId: clientId, session: s));
        }
      }
    }

    for (final entry in _archivedSessions.entries) {
      final clientId = entry.key;
      for (final s in entry.value) {
        final key = 'archived/$clientId/${s.id}';
        if (seenKeys.add(key)) {
          all.add((clientId: clientId, session: s));
        }
      }
    }

    return all;
  }

  /// Lấy toàn bộ buổi tập gắn nhãn `clientId` trực tiếp từ khóa cache cô lập theo học viên.
  List<({String clientId, WorkoutSession session})>
      getAllClientTaggedSessionsAcrossAllClients() {
    return _getAllClientTaggedSessionsAcrossAllClients();
  }

  /// Lấy toàn bộ buổi tập của tất cả học viên trong hệ thống (cả active và archive)
  /// Phục vụ tổng hợp dữ liệu thực chiến cho Thư Viện Bài Tập
  List<WorkoutSession> getAllSessionsAcrossAllClients() {
    return _getAllClientTaggedSessionsAcrossAllClients()
        .map((e) => e.session)
        .toList();
  }

  /// Lấy ID học viên ứng với buổi tập
  String? getClientIdForSession(String sessionId) {
    return _sessionToClientId[sessionId];
  }

  /// Thuật toán tự động học và đăng ký bài tập từ danh sách buổi tập
  /// Tự động chuẩn hoá tên, phân loại nhóm cơ, thiết bị và lưu vĩnh viễn vào Firestore
  Future<int> learnAndRegisterExercisesFromSessions(List<WorkoutSession> sessions) async {
    if (sessions.isEmpty) return 0;

    await seedExercisesIfNeeded();

    final existingKeys = _cachedExercises
        .map((e) => ExerciseClassifier.canonicalExerciseKey(e.name))
        .toSet();
    final List<Exercise> newlyLearned = [];

    for (final s in sessions) {
      for (final ex in s.exercises) {
        final rawName = ex.exerciseName.trim();
        final lower = rawName.toLowerCase();
        if (lower.isEmpty ||
            lower.contains('cardio') ||
            lower == 'bài tập' ||
            lower == 'exercise' ||
            _isExerciseHidden(rawName)) {
          continue;
        }

        final canonicalKey = ExerciseClassifier.canonicalExerciseKey(rawName);
        if (canonicalKey.isEmpty) continue;

        if (!existingKeys.contains(canonicalKey)) {
          existingKeys.add(canonicalKey);
          final learned = ExerciseClassifier.classifyExercise(
            rawName,
            fallbackMuscle: ex.primaryMuscle,
          );
          newlyLearned.add(learned);
        }
      }
    }

    if (newlyLearned.isNotEmpty) {
      _cachedExercises.addAll(newlyLearned);
      _deduplicateCachedExercises();
      _notifyExercisesUpdated();

      try {
        for (var i = 0; i < newlyLearned.length; i += 400) {
          final end = (i + 400 < newlyLearned.length) ? i + 400 : newlyLearned.length;
          final chunk = newlyLearned.sublist(i, end);
          final batch = _db.batch();
          for (final ex in chunk) {
            final docRef = _db.collection('exercise_library').doc(ex.id);
            batch.set(docRef, ex.toMap(), SetOptions(merge: true));
          }
          await batch.commit();
        }
      } catch (e) {
        print('Auto-learn exercises save notice: $e');
      }
    }

    return newlyLearned.length;
  }

  /// Tải toàn bộ buổi tập của tất cả học viên trong cơ sở dữ liệu
  /// Đảm bảo Thư Viện Bài Tập có đầy đủ 100% dữ liệu thực chiến ngay lập tức
  Future<List<WorkoutSession>> fetchAllSessionsAcrossAllClientsAsync() async {
    final List<WorkoutSession> all = List.from(getAllSessionsAcrossAllClients());

    try {
      for (final c in _cachedClients) {
        final sessions = await getOrFetchSessions(c.id, 'program_strength_phase3');
        for (final s in sessions) {
          _sessionToClientId[s.id] = c.id;
          if (!all.any((existing) => existing.id == s.id)) {
            all.add(s);
          }
        }
      }
      // Tự động kích hoạt học bài tập từ toàn bộ các buổi tập vừa thu thập
      await learnAndRegisterExercisesFromSessions(all);
    } catch (e) {
      print('Fetch all sessions notice: $e');
    }

    return all;
  }

  /// Lấy danh sách tất cả học viên hiện có
  List<Client> getCachedClients() {
    return List.unmodifiable(_cachedClients);
  }

  /// Tìm kiếm thông tin học viên theo id
  Client? getClientById(String clientId) {
    try {
      return _cachedClients.firstWhere((c) => c.id == clientId);
    } catch (_) {
      return null;
    }
  }

  // =========================================================================
  // BỘ TÍNH NĂNG REFRESH & ĐỒNG BỘ DỮ LIỆU TỨC THÌ (MANUAL & PULL-TO-REFRESH)
  // =========================================================================

  /// 1. Đồng bộ và làm mới danh sách Học viên
  Future<List<Client>> refreshClients(String ptId) async {
    try {
      final query = (ptId == 'pt_demo_01')
          ? _db.collection('clients')
          : _db.collection('clients').where('ptId', isEqualTo: ptId);

      QuerySnapshot<Map<String, dynamic>> snap;
      try {
        snap = await query
            .get(const GetOptions(source: Source.serverAndCache))
            .timeout(const Duration(seconds: 3));
      } catch (_) {
        snap = await query.get(const GetOptions(source: Source.cache));
      }

      final firestoreList = snap.docs
          .map((doc) => Client.fromFirestore(doc))
          .where((c) =>
              !c.id.startsWith('client_tuan') &&
              !c.id.startsWith('client_hang') &&
              c.fullName != 'Tuấn Akigai' &&
              c.fullName != 'Trần Minh Hằng')
          .toList();

      for (final c in firestoreList) {
        final idx = _cachedClients.indexWhere((x) => x.id == c.id);
        if (idx >= 0) {
          _cachedClients[idx] = c;
        } else {
          _cachedClients.add(c);
        }
      }

      final firestoreIds = firestoreList.map((d) => d.id).toSet();
      _cachedClients.removeWhere((c) =>
          (c.ptId == ptId || ptId == 'pt_demo_01') &&
          !firestoreIds.contains(c.id));

      _notifyClientsUpdated(ptId);
      return _getCachedClientsList(ptId);
    } catch (e) {
      print('Refresh clients notice: $e');
      return _getCachedClientsList(ptId);
    }
  }

  /// 2. Đồng bộ và làm mới Giáo án & Buổi tập của một học viên
  Future<List<WorkoutSession>> refreshProgramSessions(String clientId, String programId) async {
    try {
      QuerySnapshot<Map<String, dynamic>> snap;
      try {
        snap = await _db
            .collection('clients')
            .doc(clientId)
            .collection('programs')
            .doc(programId)
            .collection('sessions')
            .get(const GetOptions(source: Source.serverAndCache))
            .timeout(const Duration(seconds: 3));
      } catch (_) {
        snap = await _db
            .collection('clients')
            .doc(clientId)
            .collection('programs')
            .doc(programId)
            .collection('sessions')
            .get(const GetOptions(source: Source.cache));
      }

      final list = snap.docs.map((doc) => WorkoutSession.fromFirestore(doc)).toList();
      for (final s in list) {
        _sessionToClientId[s.id] = clientId;
      }
      list.sort((a, b) {
        final w = a.weekNumber.compareTo(b.weekNumber);
        return w != 0 ? w : a.sessionNumber.compareTo(b.sessionNumber);
      });
      _clientSessionsCache['$clientId/$programId'] = list;
      _notifySessionsUpdated(clientId, programId);
      return list;
    } catch (e) {
      print('Refresh sessions notice: $e');
      return List<WorkoutSession>.from(_clientSessionsCache['$clientId/$programId'] ?? const []);
    }
  }

  /// 3. Đồng bộ và làm mới Chỉ số InBody của một học viên
  Future<List<Biometrics>> refreshBiometrics(String clientId) async {
    await _loadDeletedBiometricsIds(clientId);
    final backup = await _loadLocalBiometricsBackup(clientId);
    final localExisting = _mergeBiometricsLists(
      clientId,
      _cachedBiometrics[clientId] ?? const [],
      backup,
    );
    try {
      QuerySnapshot<Map<String, dynamic>> snap;
      try {
        snap = await _db
            .collection('clients')
            .doc(clientId)
            .collection('biometrics')
            .get(const GetOptions(source: Source.serverAndCache))
            .timeout(const Duration(seconds: 3));
      } catch (_) {
        snap = await _db
            .collection('clients')
            .doc(clientId)
            .collection('biometrics')
            .get(const GetOptions(source: Source.cache));
      }

      final remoteList =
          snap.docs.map((doc) => Biometrics.fromFirestore(doc)).toList();
      final merged = _mergeBiometricsLists(clientId, remoteList, localExisting);
      _cachedBiometrics[clientId] = merged;
      _notifyBiometricsUpdated(clientId);
      await _saveLocalBiometricsBackup(clientId, merged);
      return merged;
    } catch (e) {
      print('Refresh biometrics notice: $e');
      if (localExisting.isNotEmpty) {
        _cachedBiometrics[clientId] = localExisting;
      }
      return _cachedBiometrics[clientId] ?? [];
    }
  }

  /// 4. Đồng bộ và làm mới Thư viện bài tập
  Future<List<Exercise>> refreshExercises() async {
    _initExerciseBlacklistListener();
    try {
      QuerySnapshot<Map<String, dynamic>> snap;
      try {
        snap = await _db
            .collection('exercise_library')
            .get(const GetOptions(source: Source.serverAndCache))
            .timeout(const Duration(seconds: 3));
      } catch (_) {
        snap = await _db
            .collection('exercise_library')
            .get(const GetOptions(source: Source.cache));
      }

      if (snap.docs.isNotEmpty) {
        final list = snap.docs.map((doc) => Exercise.fromFirestore(doc)).toList();
        for (final ex in list) {
          if (_hiddenExerciseNames.contains(ex.name.toLowerCase().trim())) {
            continue;
          }
          final idx = _cachedExercises.indexWhere((x) => x.id == ex.id);
          if (idx >= 0) {
            _cachedExercises[idx] = ex;
          } else {
            _cachedExercises.add(ex);
          }
        }
        _cachedExercises.removeWhere((e) => _hiddenExerciseNames.contains(e.name.toLowerCase().trim()));
        _notifyExercisesUpdated();
        return _cachedExercises;
      }
      return _cachedExercises;
    } catch (e) {
      print('Refresh exercises notice: $e');
      return _cachedExercises;
    }
  }

  /// 5. Đồng bộ toàn bộ dữ liệu ứng dụng
  Future<void> refreshAndSyncAll({
    required String ptId,
    String? clientId,
    String? programId,
  }) async {
    SyncService.instance.setSyncing(true, message: 'Đang đồng bộ dữ liệu...');
    try {
      final futures = <Future>[
        refreshClients(ptId),
        refreshExercises(),
      ];
      if (clientId != null) {
        futures.add(refreshBiometrics(clientId));
        if (programId != null) {
          futures.add(refreshProgramSessions(clientId, programId));
        }
      }
      final results = await Future.wait(futures);
      final clients = results[0] as List<Client>;
      if (clients.isNotEmpty) {
        await prefetchClients(clients, maxCount: 6, force: true);
      }
      SyncService.instance.setSyncing(false, message: 'Đã hoàn tất đồng bộ');
    } catch (e) {
      SyncService.instance.setSyncing(false, message: 'Đồng bộ ngoại tuyến hoàn tất');
    }
  }

  // =========================================================================
  // 6. THUẬT TOÁN PREFETCH THÔNG MINH (SMART PREFETCH & BACKGROUND CACHING)
  // Tự động nạp trước dữ liệu giáo án, InBody và bài tập ngầm để mở tức thì 0ms
  // =========================================================================
  static final Set<String> _prefetchedClientIds = {};
  static final Map<String, DateTime> _clientPrefetchTimestamps = {};
  static bool _isPrefetching = false;
  static bool get isPrefetching => _isPrefetching;

  static final StreamController<bool> _prefetchStatusController = StreamController<bool>.broadcast();
  Stream<bool> get prefetchStatusStream => _prefetchStatusController.stream;

  /// Kiểm tra xem học viên đã được nạp trước dữ liệu vào bộ nhớ chưa
  bool isClientPrefetched(String clientId) => _prefetchedClientIds.contains(clientId);

  /// Nạp trước toàn bộ dữ liệu của 1 học viên (Giáo án, InBody, Dinh dưỡng)
  /// [force] = true: bỏ qua TTL và ép tải lại từ server
  Future<void> prefetchClientData(
    String clientId, {
    String programId = 'program_strength_phase3',
    bool force = false,
  }) async {
    final now = DateTime.now();
    final lastTime = _clientPrefetchTimestamps[clientId];
    // Nếu đã nạp trong vòng 10 phút và không ép buộc thì bỏ qua để tiết kiệm băng thông
    if (!force && lastTime != null && now.difference(lastTime).inMinutes < 10) {
      return;
    }

    _clientPrefetchTimestamps[clientId] = now;
    _prefetchedClientIds.add(clientId);

    try {
      // Tải song song cả Giáo án, Buổi tập, InBody và MealPlan
      await Future.wait([
        refreshProgramSessions(clientId, programId),
        refreshBiometrics(clientId),
        getMealPlan(clientId, 'default_plan'),
      ]);
    } catch (e) {
      print('Prefetch client data notice: $e');
    }
  }

  /// Nạp trước danh sách học viên ưu tiên (mặc định nạp 6 học viên gần nhất / đang hoạt động)
  /// Giúp HLV bấm vào bất kỳ học viên nào cũng hiển thị tức thì không cần chờ mạng
  Future<void> prefetchClients(
    List<Client> clients, {
    int maxCount = 6,
    bool force = false,
  }) async {
    if (_isPrefetching || clients.isEmpty) return;
    _isPrefetching = true;
    if (!_prefetchStatusController.isClosed) {
      _prefetchStatusController.add(true);
    }

    try {
      // Ưu tiên học viên trạng thái 'active' trước, rồi tới học viên có ngày bắt đầu mới nhất
      final sortedClients = List<Client>.from(clients)
        ..sort((a, b) {
          if (a.status == 'active' && b.status != 'active') return -1;
          if (a.status != 'active' && b.status == 'active') return 1;
          return b.startDate.compareTo(a.startDate);
        });

      final targetClients = sortedClients.take(maxCount).toList();

      // Xử lý nạp song song từng cụm 2 học viên một lúc để tối ưu CPU & mạng di động
      for (int i = 0; i < targetClients.length; i += 2) {
        final chunk = targetClients.skip(i).take(2);
        await Future.wait(
          chunk.map((c) => prefetchClientData(c.id, force: force)),
        );
      }
    } catch (e) {
      print('Prefetch clients notice: $e');
    } finally {
      _isPrefetching = false;
      if (!_prefetchStatusController.isClosed) {
        _prefetchStatusController.add(false);
      }
    }
  }

  /// Nạp trước toàn bộ tài nguyên cốt lõi khi khởi động app:
  /// 1. Thư viện 40+ bài tập chuẩn hoá
  /// 2. Danh sách học viên của HLV
  /// 3. Top học viên tích cực
  Future<void> prefetchAppStartupData(
    String ptId, {
    bool force = false,
  }) async {
    try {
      final results = await Future.wait([
        refreshExercises(),
        refreshClients(ptId),
      ]);
      final clients = results[1] as List<Client>;
      if (clients.isNotEmpty) {
        await prefetchClients(clients, maxCount: 6, force: force);
      }
    } catch (e) {
      print('Prefetch app startup data notice: $e');
    }
  }
}
