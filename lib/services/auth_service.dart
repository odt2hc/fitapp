import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/pt_user.dart';

class AuthService extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  static const String _keyDemoMode = 'fitapp_is_demo_mode';
  static const String _keyPtName = 'fitapp_saved_pt_name';

  bool _isDemoMode = false;
  PTUser? _demoUser;

  AuthService() {
    _restoreAuthSession();
  }

  bool get isDemoMode => _isDemoMode;
  User? get currentUser => _auth.currentUser;
  bool get isAuthenticated => currentUser != null || _isDemoMode;
  String get activePtId => currentUser?.uid ?? (_demoUser?.id ?? 'pt_demo_01');
  PTUser? get currentPtProfile => _demoUser;

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// Khôi phục phiên đăng nhập khi khởi động app ở chế độ ngoại tuyến (Offline Boot)
  Future<void> _restoreAuthSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedDemo = prefs.getBool(_keyDemoMode) ?? false;
      if (savedDemo) {
        _isDemoMode = true;
        _demoUser = PTUser(
          id: 'pt_demo_01',
          fullName: prefs.getString(_keyPtName) ?? 'Coach Tuấn (PT Pro)',
          email: 'coach.tuan@fitapp.com',
          role: 'pt',
          createdAt: DateTime.now(),
        );
        notifyListeners();
      }
    } catch (_) {}
  }

  /// Đăng nhập bằng tài khoản Google (hỗ trợ cả Web & Mobile)
  Future<UserCredential?> signInWithGoogle() async {
    UserCredential userCredential;

    if (kIsWeb) {
      final GoogleAuthProvider googleProvider = GoogleAuthProvider();
      googleProvider.addScope('email');
      googleProvider.addScope('profile');
      userCredential = await _auth.signInWithPopup(googleProvider);
    } else {
      final GoogleSignIn googleSignIn = GoogleSignIn(
        scopes: ['email', 'profile'],
        serverClientId: '56014625491-vhvbfo1da5cn5eqcgjjrttmt52lpmdn5.apps.googleusercontent.com',
      );
      final GoogleSignInAccount? googleUser = await googleSignIn.signIn();
      if (googleUser == null) {
        return null;
      }

      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      final OAuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
      userCredential = await _auth.signInWithCredential(credential);
    }

    final user = userCredential.user;
    if (user != null) {
      try {
        final docRef = _db.collection('users').doc(user.uid);
        final doc = await docRef.get(const GetOptions(source: Source.serverAndCache)).timeout(const Duration(seconds: 3));
        if (!doc.exists) {
          final pt = PTUser(
            id: user.uid,
            fullName: user.displayName?.isNotEmpty == true ? user.displayName! : 'Huấn luyện viên PT',
            email: user.email ?? '',
            role: 'pt',
            createdAt: DateTime.now(),
          );
          await docRef.set(pt.toMap());
        }
      } catch (_) {}
    }

    _isDemoMode = false;
    _persistDemoMode(false);
    notifyListeners();
    return userCredential;
  }

  /// Đăng nhập chế độ Trải nghiệm nhanh (Demo Mode 1 chạm)
  void signInWithDemoAccount() {
    _isDemoMode = true;
    _demoUser = PTUser(
      id: 'pt_demo_01',
      fullName: 'Coach Tuấn (PT Pro)',
      email: 'coach.tuan@fitapp.com',
      role: 'pt',
      createdAt: DateTime.now(),
    );
    _persistDemoMode(true, name: 'Coach Tuấn (PT Pro)');
    notifyListeners();
  }

  Future<void> _persistDemoMode(bool isDemo, {String? name}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyDemoMode, isDemo);
      if (name != null) {
        await prefs.setString(_keyPtName, name);
      }
    } catch (_) {}
  }

  /// Đăng nhập PT bằng Email/Password
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    final cred = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    _isDemoMode = false;
    _persistDemoMode(false);
    notifyListeners();
    return cred;
  }

  /// Đăng ký tài khoản PT mới và tạo bản ghi trong users/{ptId}
  Future<UserCredential> registerPT({
    required String fullName,
    required String email,
    required String password,
  }) async {
    final cred = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    if (cred.user != null) {
      final pt = PTUser(
        id: cred.user!.uid,
        fullName: fullName.trim(),
        email: email.trim(),
        role: 'pt',
        createdAt: DateTime.now(),
      );
      try {
        await _db.collection('users').doc(cred.user!.uid).set(pt.toMap());
      } catch (_) {}
    }

    _isDemoMode = false;
    _persistDemoMode(false);
    notifyListeners();
    return cred;
  }

  /// Lấy thông tin chi tiết PT từ Firestore (hỗ trợ đọc tức thì từ cache khi ngoại tuyến)
  Future<PTUser?> getPTProfile(String ptId) async {
    if (_isDemoMode && _demoUser != null) return _demoUser;
    try {
      final doc = await _db
          .collection('users')
          .doc(ptId)
          .get(const GetOptions(source: Source.serverAndCache))
          .timeout(const Duration(seconds: 3));
      if (!doc.exists) return null;
      return PTUser.fromFirestore(doc);
    } catch (_) {
      try {
        final doc = await _db
            .collection('users')
            .doc(ptId)
            .get(const GetOptions(source: Source.cache));
        if (doc.exists) return PTUser.fromFirestore(doc);
      } catch (_) {}
      return null;
    }
  }

  Future<void> signOut() async {
    _isDemoMode = false;
    _demoUser = null;
    await _persistDemoMode(false);
    await _auth.signOut();
    notifyListeners();
  }
}
