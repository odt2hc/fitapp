import '../../models/exercise.dart';

/// Thuật toán chuyên sâu chuẩn hoá tên đầy đủ (không viết tắt), khử trùng lặp
/// và tự động phân loại bài tập từ log Excel của HLV/PT.
class ExerciseClassifier {
  /// Bảng ánh xạ trực tiếp các tên viết tắt / sai chính tả / biến thể trùng lặp phổ biến
  /// về tên tiếng Anh chuẩn, đầy đủ và thống nhất.
  static const Map<String, String> _exactAliasMap = {
    // Squat & Chân trước
    'hb atg squat': 'High Bar Deep Squat',
    'high bar atg squat': 'High Bar Deep Squat',
    'atg squat': 'High Bar Deep Squat',
    'high bar deep squat': 'High Bar Deep Squat',
    'hb squat': 'High Bar Back Squat',
    'high bar squat': 'High Bar Back Squat',
    'high bar back squat': 'High Bar Back Squat',
    'lb squat': 'Low Bar Back Squat',
    'low bar squat': 'Low Bar Back Squat',
    'low bar back squat': 'Low Bar Back Squat',
    'bb squat': 'Barbell Back Squat',
    'barbell squat': 'Barbell Back Squat',
    'back squat': 'Barbell Back Squat',
    'barbell back squat': 'Barbell Back Squat',
    'squat': 'Barbell Back Squat',
    'front squat': 'Front Squat',
    'hack squat': 'Hack Squat',
    'bss': 'Bulgarian Split Squat',
    'bbs': 'Bulgarian Split Squat',
    'bulgarian split squat': 'Bulgarian Split Squat',
    'bulgarian squat': 'Bulgarian Split Squat',
    'leg ext': 'Leg Extension',
    'leg extension': 'Leg Extension',
    'quad extension': 'Leg Extension',
    'leg press': 'Leg Press 45°',
    'leg press 45': 'Leg Press 45°',
    'leg press 45°': 'Leg Press 45°',
    'lunge': 'Lunge',
    'lunge zercher lunge': 'Lunge',
    'walking lunge': 'Walking Lunge',

    // Deadlift & Chuỗi sau / Mông
    'rdl': 'Romanian Deadlift',
    'romanian deadlift': 'Romanian Deadlift',
    'bb rdl': 'Romanian Deadlift',
    'barbell rdl': 'Romanian Deadlift',
    'barbell romanian deadlift': 'Romanian Deadlift',
    'db rdl': 'Dumbbell Romanian Deadlift',
    'dumbbell rdl': 'Dumbbell Romanian Deadlift',
    'dumbbell romanian deadlift': 'Dumbbell Romanian Deadlift',
    'sl rdl': 'Single-Leg Romanian Deadlift',
    'single leg rdl': 'Single-Leg Romanian Deadlift',
    'single leg romanian deadlift': 'Single-Leg Romanian Deadlift',
    'sldl': 'Stiff-Legged Deadlift',
    'stiff leg dl': 'Stiff-Legged Deadlift',
    'stiff leg deadlift': 'Stiff-Legged Deadlift',
    'stiff legged deadlift': 'Stiff-Legged Deadlift',
    'dl': 'Conventional Deadlift',
    'conv dl': 'Conventional Deadlift',
    'conventional dl': 'Conventional Deadlift',
    'conventional deadlift': 'Conventional Deadlift',
    'deadlift': 'Conventional Deadlift',
    'bb deadlift': 'Conventional Deadlift',
    'sumo dl': 'Sumo Deadlift',
    'sumo deadlift': 'Sumo Deadlift',
    'block dl': 'Block Deadlift',
    'block deadlift': 'Block Deadlift',
    'trap bar dl': 'Trap Bar Deadlift',
    'hex bar dl': 'Trap Bar Deadlift',
    'trap bar deadlift': 'Trap Bar Deadlift',
    'leg curt': 'Leg Curl',
    'leg curl': 'Leg Curl',
    'lying seated leg curl': 'Leg Curl',
    'hamstring curl': 'Leg Curl',
    'hip thurst': 'Barbell Hip Thrust',
    'hip thrust': 'Barbell Hip Thrust',
    'bb hip thrust': 'Barbell Hip Thrust',
    'barbell hip thrust': 'Barbell Hip Thrust',
    'hip abd': 'Hip Abduction',
    'hip abduction': 'Hip Abduction',
    'abductor': 'Hip Abduction',
    'abduction machine': 'Hip Abduction',
    'hip add': 'Hip Adduction',
    'hip adduction': 'Hip Adduction',
    'adductor': 'Hip Adduction',
    'adduction machine': 'Hip Adduction',

    // Ngực
    'bp': 'Barbell Bench Press',
    'bb bp': 'Barbell Bench Press',
    'barbell bp': 'Barbell Bench Press',
    'bench press': 'Barbell Bench Press',
    'bb bench': 'Barbell Bench Press',
    'bb bench press': 'Barbell Bench Press',
    'barbell bench press': 'Barbell Bench Press',
    'flat bench': 'Barbell Bench Press',
    'flat bench press': 'Barbell Bench Press',
    'db bp': 'Dumbbell Bench Press',
    'db bench': 'Dumbbell Bench Press',
    'db bench press': 'Dumbbell Bench Press',
    'dumbbell bench press': 'Dumbbell Bench Press',
    'flat db press': 'Dumbbell Bench Press',
    'inc bp': 'Incline Barbell Bench Press',
    'inc bb bp': 'Incline Barbell Bench Press',
    'incline bp': 'Incline Barbell Bench Press',
    'incline bench': 'Incline Barbell Bench Press',
    'incline bench press': 'Incline Barbell Bench Press',
    'incline bb bench': 'Incline Barbell Bench Press',
    'incline bb bench press': 'Incline Barbell Bench Press',
    'incline barbell bench press': 'Incline Barbell Bench Press',
    'inc db bp': 'Incline Dumbbell Bench Press',
    'db inc bp': 'Incline Dumbbell Bench Press',
    'db incline bp': 'Incline Dumbbell Bench Press',
    'db incline bench': 'Incline Dumbbell Bench Press',
    'db incline bench press': 'Incline Dumbbell Bench Press',
    'incline db bench': 'Incline Dumbbell Bench Press',
    'incline db bench press': 'Incline Dumbbell Bench Press',
    'incline db press': 'Incline Dumbbell Bench Press',
    'db incline press': 'Incline Dumbbell Bench Press',
    'incline dumbbell press': 'Incline Dumbbell Bench Press',
    'incline dumbbell bench press': 'Incline Dumbbell Bench Press',
    'inc bb bsmith': 'Incline Smith Machine Bench Press',
    'incline bb bsmith': 'Incline Smith Machine Bench Press',
    'incline bb smith': 'Incline Smith Machine Bench Press',
    'incline bb bench press smith': 'Incline Smith Machine Bench Press',
    'incline smith': 'Incline Smith Machine Bench Press',
    'incline smith bench': 'Incline Smith Machine Bench Press',
    'incline smith bench press': 'Incline Smith Machine Bench Press',
    'incline smith press': 'Incline Smith Machine Bench Press',
    'smith incline bench press': 'Incline Smith Machine Bench Press',
    'incline smith machine bench press': 'Incline Smith Machine Bench Press',
    'incline barbell smith machine': 'Incline Smith Machine Bench Press',
    'dec bp': 'Decline Barbell Bench Press',
    'decline bench': 'Decline Barbell Bench Press',
    'decline bench press': 'Decline Barbell Bench Press',
    'decline barbell bench press': 'Decline Barbell Bench Press',
    'cgbp': 'Close Grip Bench Press',
    'close grip bp': 'Close Grip Bench Press',
    'close grip bench': 'Close Grip Bench Press',
    'close grip bench press': 'Close Grip Bench Press',
    'bench press machine': 'Chest Press Machine',
    'chest press machine': 'Chest Press Machine',
    'machine chest press': 'Chest Press Machine',
    'db press': 'Dumbbell Press',
    'dumbbell press': 'Dumbbell Press',
    'db fly': 'Dumbbell Chest Fly',
    'dumbbell fly': 'Dumbbell Chest Fly',
    'db chest fly': 'Dumbbell Chest Fly',
    'dumbbell chest fly': 'Dumbbell Chest Fly',
    'pec deck': 'Pec Deck Chest Fly',
    'pec fly': 'Pec Deck Chest Fly',
    'chest fly machine': 'Pec Deck Chest Fly',
    'high cable fly': 'High Cable Fly',

    // Vai
    'ohp': 'Barbell Overhead Press',
    'bb ohp': 'Barbell Overhead Press',
    'overhead press': 'Barbell Overhead Press',
    'barbell overhead press': 'Barbell Overhead Press',
    'military press': 'Barbell Overhead Press',
    'db ohp': 'Dumbbell Shoulder Press',
    'db shoulder press': 'Dumbbell Shoulder Press',
    'dumbbell shoulder press': 'Dumbbell Shoulder Press',
    'shoulder press machine': 'Shoulder Press Machine',
    'machine shoulder press': 'Shoulder Press Machine',
    'bb z press': 'Barbell Z-Press',
    'barbell z press': 'Barbell Z-Press',
    'db thurster': 'Dumbbell Thruster',
    'db thruster': 'Dumbbell Thruster',
    'dumbbell thruster': 'Dumbbell Thruster',
    'lat raise': 'Dumbbell Lateral Raise',
    'db lat raise': 'Dumbbell Lateral Raise',
    'db lateral raise': 'Dumbbell Lateral Raise',
    'lateral raise': 'Lateral Raise',
    'side raise': 'Dumbbell Lateral Raise',
    'facepull': 'Cable Face Pull',
    'face pull': 'Cable Face Pull',
    'cable facepull': 'Cable Face Pull',
    'cable face pull': 'Cable Face Pull',
    'db reverse fly': 'Dumbbell Rear Delt Fly',
    'reverse fly': 'Dumbbell Rear Delt Fly',
    'rear delt fly': 'Dumbbell Rear Delt Fly',
    'dumbbell rear delt fly': 'Dumbbell Rear Delt Fly',

    // Lưng & Xô
    'lat pull down': 'Lat Pulldown',
    'lat pulldown': 'Lat Pulldown',
    'wide grip lat pulldown': 'Lat Pulldown',
    'iliac pulldown': 'Iliac Pulldown',
    'pull down machine': 'Lat Pulldown Machine',
    'pulldown machine': 'Lat Pulldown Machine',
    'lat pulldown machine': 'Lat Pulldown Machine',
    'cg pulldown': 'Close Grip Lat Pulldown',
    'close grip pull down': 'Close Grip Lat Pulldown',
    'close grip pulldown': 'Close Grip Lat Pulldown',
    'close grip lat pulldown': 'Close Grip Lat Pulldown',
    'low lat machine': 'Low Lat Machine Row',
    'low lat machine row': 'Low Lat Machine Row',
    'low row machine': 'Low Lat Machine Row',
    'pull up': 'Pull Up',
    'pullup': 'Pull Up',
    'bw pull up': 'Pull Up',
    'chin up': 'Chin Up',
    'chinup': 'Chin Up',
    'bw chin up': 'Chin Up',
    'bb row': 'Barbell Row',
    'barbell row': 'Barbell Row',
    'bent over row': 'Barbell Bent-Over Row',
    'bent over bb row': 'Barbell Bent-Over Row',
    'barbell bent over row': 'Barbell Bent-Over Row',
    'pendlay row': 'Pendlay Row',
    'reverse grip row': 'Reverse Grip Barbell Row',
    'rev grip row': 'Reverse Grip Barbell Row',
    'underhand row': 'Reverse Grip Barbell Row',
    'reverse grip barbell row': 'Reverse Grip Barbell Row',
    'db row': 'Single-Arm Dumbbell Row',
    'one arm db row': 'Single-Arm Dumbbell Row',
    'single arm db row': 'Single-Arm Dumbbell Row',
    '1 arm db row': 'Single-Arm Dumbbell Row',
    'single arm dumbbell row': 'Single-Arm Dumbbell Row',
    'cs row': 'Chest Supported Row',
    'chest supported row': 'Chest Supported Row',
    'seated cable row': 'Seated Cable Row',
    'cable row': 'Seated Cable Row',
    'wide grip row': 'Wide Grip Seated Row',
    'wide grip seated row': 'Wide Grip Seated Row',
    'hyperextension': 'Back Hyperextension',
    'back ext': 'Back Hyperextension',
    'back extension': 'Back Hyperextension',
    'back hyperextension': 'Back Hyperextension',

    // Tay
    'ez curl': 'EZ-Bar Biceps Curl',
    'ez bar curl': 'EZ-Bar Biceps Curl',
    'dip': 'Parallel Bar Dips',
    'dips': 'Parallel Bar Dips',
    'bar dips': 'Parallel Bar Dips',
    'parallel bar dips': 'Parallel Bar Dips',
    'tricept push down': 'Cable Triceps Pushdown',
    'tricep push down': 'Cable Triceps Pushdown',
    'triceps push down': 'Cable Triceps Pushdown',
    'tricep pushdown': 'Cable Triceps Pushdown',
    'triceps pushdown': 'Cable Triceps Pushdown',
    'cable tricep pushdown': 'Cable Triceps Pushdown',
    'cable triceps pushdown': 'Cable Triceps Pushdown',
    'tricept rope down': 'Rope Triceps Pushdown',
    'tricep rope down': 'Rope Triceps Pushdown',
    'triceps rope down': 'Rope Triceps Pushdown',
    'tricep rope pushdown': 'Rope Triceps Pushdown',
    'triceps rope pushdown': 'Rope Triceps Pushdown',
    'rope pushdown': 'Rope Triceps Pushdown',
    'rope triceps pushdown': 'Rope Triceps Pushdown',
    'cable overhead triceps': 'Cable Overhead Triceps Extension',
    'overhead tricep extension': 'Cable Overhead Triceps Extension',
    'cable overhead triceps extension': 'Cable Overhead Triceps Extension',
    'bb curl': 'Barbell Biceps Curl',
    'barbell curl': 'Barbell Biceps Curl',
    'bb bicep curl': 'Barbell Biceps Curl',
    'bb biceps curl': 'Barbell Biceps Curl',
    'barbell db biceps curl': 'Barbell Biceps Curl',
    'barbell biceps curl': 'Barbell Biceps Curl',
    'db curl': 'Dumbbell Biceps Curl',
    'dumbbell curl': 'Dumbbell Biceps Curl',
    'db bicep curl': 'Dumbbell Biceps Curl',
    'db biceps curl': 'Dumbbell Biceps Curl',
    'dumbbell biceps curl': 'Dumbbell Biceps Curl',
    'hammer curl': 'Dumbbell Hammer Curl',
    'db hammer curl': 'Dumbbell Hammer Curl',
    'dumbbell hammer curl': 'Dumbbell Hammer Curl',

    // Bụng / Lõi
    'hlr': 'Hanging Leg Raise',
    'hanging leg raise': 'Hanging Leg Raise',
    'ab wheel': 'Ab Wheel Rollout',
    'ab rollout': 'Ab Wheel Rollout',
    'ab wheel rollout': 'Ab Wheel Rollout',
    'plank with swiss ball': 'Plank with Swiss Ball',
  };

  /// Khử dấu ngoặc viết tắt dư thừa (như `(RDL)`, `(BSS)`, `(OHP)`, `(Smith)`)
  static String _preprocessRawName(String raw) {
    var name = raw.trim();
    if (name.isEmpty) return '';

    // Loại bỏ hậu tố mẫu trong file Excel xuất ra
    name = name.replaceAll(RegExp(r'\(Mẫu khởi tạo\)', caseSensitive: false), '');
    // Biến `(Smith)` thành `Smith Machine` trước khi dọn ngoặc viết tắt
    name = name.replaceAll(RegExp(r'\(Smith\)', caseSensitive: false), ' Smith Machine ');
    // Loại bỏ các chú thích viết tắt hoặc ghi chú trạng thái trong ngoặc đơn
    name = name.replaceAll(
      RegExp(
        r'\((RDL|BSS|BBS|OHP|Abd|Add|DL|BP|DB|BB|BW|SL|SM|Rear Delt|Bodyweight\s*/\s*Assisted|Bodyweight\s*/\s*Weighted)\)',
        caseSensitive: false,
      ),
      '',
    );

    name = name
        .replaceAll('_', ' ')
        .replaceAll(RegExp(r'\bpull[-\s]+ups?\b', caseSensitive: false), 'pull up')
        .replaceAll(RegExp(r'\bchin[-\s]+ups?\b', caseSensitive: false), 'chin up')
        .replaceAll(RegExp(r'\bpush[-\s]+ups?\b', caseSensitive: false), 'push up')
        .replaceAll(RegExp(r'\bsingle[-\s]+leg\b', caseSensitive: false), 'single leg')
        .replaceAll(RegExp(r'\bsingle[-\s]+arm\b', caseSensitive: false), 'single arm')
        .replaceAll(RegExp(r'\bbent[-\s]+over\b', caseSensitive: false), 'bent over')
        .replaceAll(RegExp(r'\bz[-\s]+press\b', caseSensitive: false), 'z press')
        .replaceAll(RegExp(r'\bt[-\s]+bar\b', caseSensitive: false), 't bar')
        .replaceAll(RegExp(r'\s*[/|]+\s*'), ' ')
        .replaceAll(RegExp(r'[()]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    return name;
  }

  static String _buildLookupKey(String preprocessed) {
    return preprocessed
        .toLowerCase()
        .replaceAll('-', ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  /// Chuẩn hoá tên bài tập về dạng đầy đủ (hạn chế viết tắt, sửa lỗi gõ của PT,
  /// gộp các biến thể trùng nhau).
  static String cleanExerciseName(String raw) {
    final preprocessed = _preprocessRawName(raw);
    if (preprocessed.isEmpty) return 'Bài tập';

    final exactKey = _buildLookupKey(preprocessed);
    final exactMatch = _exactAliasMap[exactKey];
    if (exactMatch != null) return exactMatch;

    // Mở rộng thông minh theo từng cụm/từ viết tắt cho bài tập chưa có trong từ điển
    var expanded = preprocessed;
    final tokenReplacements = <RegExp, String>{
      RegExp(r'\bpush down\b', caseSensitive: false): 'Pushdown',
      RegExp(r'\bpull down\b', caseSensitive: false): 'Pulldown',
      RegExp(r'\bfacepull\b', caseSensitive: false): 'Face Pull',
      RegExp(r'\btricepts?\b|\btricep\b', caseSensitive: false): 'Triceps',
      RegExp(r'\bbicepts?\b|\bbicep\b', caseSensitive: false): 'Biceps',
      RegExp(r'\bthurster\b', caseSensitive: false): 'Thruster',
      RegExp(r'\bthurst\b', caseSensitive: false): 'Thrust',
      RegExp(r'\bleg curt\b', caseSensitive: false): 'Leg Curl',
      RegExp(r'\bbsmith\b|\bsmith mach\b|\bsm\b', caseSensitive: false): 'Smith Machine',
      RegExp(r'\binc\b', caseSensitive: false): 'Incline',
      RegExp(r'\bdec\b', caseSensitive: false): 'Decline',
      RegExp(r'\bbb\b', caseSensitive: false): 'Barbell',
      RegExp(r'\bdb\b', caseSensitive: false): 'Dumbbell',
      RegExp(r'\bkb\b', caseSensitive: false): 'Kettlebell',
      RegExp(r'\bbw\b', caseSensitive: false): 'Bodyweight',
      RegExp(r'\bez[-\s]?bar\b|\bez\b', caseSensitive: false): 'EZ-Bar',
      RegExp(r'\bmach\b', caseSensitive: false): 'Machine',
      RegExp(r'\bext\b', caseSensitive: false): 'Extension',
      RegExp(r'\babd\b', caseSensitive: false): 'Abduction',
      RegExp(r'\badd\b', caseSensitive: false): 'Adduction',
      RegExp(r'\balt\b', caseSensitive: false): 'Alternating',
      RegExp(r'\bconc\b', caseSensitive: false): 'Concentration',
      RegExp(r'\bhb\b', caseSensitive: false): 'High Bar',
      RegExp(r'\blb\b', caseSensitive: false): 'Low Bar',
      RegExp(r'\batg\b', caseSensitive: false): 'Deep',
      RegExp(r'\bsl\b', caseSensitive: false): 'Single-Leg',
      RegExp(r'\bsa\b', caseSensitive: false): 'Single-Arm',
      RegExp(r'\brev\b', caseSensitive: false): 'Reverse',
      RegExp(r'\bcg\b', caseSensitive: false): 'Close Grip',
      RegExp(r'\bwg\b', caseSensitive: false): 'Wide Grip',
      RegExp(r'\bng\b', caseSensitive: false): 'Neutral Grip',
      RegExp(r'\bcs\b', caseSensitive: false): 'Chest Supported',
      RegExp(r'\brdl\b', caseSensitive: false): 'Romanian Deadlift',
      RegExp(r'\bsldl\b', caseSensitive: false): 'Stiff-Legged Deadlift',
      RegExp(r'\bdl\b', caseSensitive: false): 'Deadlift',
      RegExp(r'\bbp\b', caseSensitive: false): 'Bench Press',
      RegExp(r'\bbss\b|\bbbs\b', caseSensitive: false): 'Bulgarian Split Squat',
      RegExp(r'\bohp\b', caseSensitive: false): 'Overhead Press',
    };

    for (final entry in tokenReplacements.entries) {
      expanded = expanded.replaceAll(entry.key, entry.value);
    }

    // Sau khi mở rộng từ viết tắt, kiểm tra lại bảng ánh xạ chuẩn một lần nữa
    final expandedLookup = _buildLookupKey(expanded);
    final postExpansionMatch = _exactAliasMap[expandedLookup];
    if (postExpansionMatch != null) return postExpansionMatch;

    // Loại bỏ từ lặp liền kề (VD: "Barbell Barbell Curl") và định dạng Title Case chuẩn
    final rawWords = expanded.split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    final List<String> formattedWords = [];
    for (final w in rawWords) {
      final formatted = _formatTitleToken(w);
      if (formattedWords.isNotEmpty &&
          formattedWords.last.toLowerCase() == formatted.toLowerCase()) {
        continue;
      }
      formattedWords.add(formatted);
    }

    final result = formattedWords.join(' ').trim();
    return result.isEmpty ? 'Bài tập' : result;
  }

  static String _formatTitleToken(String token) {
    final lower = token.toLowerCase();
    const specialForms = <String, String>{
      'ez-bar': 'EZ-Bar',
      'z-press': 'Z-Press',
      't-bar': 'T-Bar',
      'single-arm': 'Single-Arm',
      'single-leg': 'Single-Leg',
      'stiff-legged': 'Stiff-Legged',
      'bent-over': 'Bent-Over',
      'with': 'with',
    };
    if (specialForms.containsKey(lower)) {
      return specialForms[lower]!;
    }
    if (token.contains('-')) {
      return token
          .split('-')
          .where((p) => p.isNotEmpty)
          .map((p) => p[0].toUpperCase() + p.substring(1).toLowerCase())
          .join('-');
    }
    return token[0].toUpperCase() + token.substring(1).toLowerCase();
  }

  /// Khoá định danh chuẩn để gom nhóm & khử trùng lặp bài tập ở mọi màn hình.
  static String canonicalExerciseKey(String raw) {
    return cleanExerciseName(raw)
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\u00C0-\u024F\u1E00-\u1EFF]+'), ' ')
        .trim();
  }

  /// Gộp danh sách bài tập bị trùng biến thể (ví dụ `RDL` và `Romanian Deadlift`),
  /// chuẩn hoá tên đầy đủ và giữ lại bản ghi giàu thông tin nhất.
  static List<Exercise> deduplicateExercises(List<Exercise> exercises) {
    final Map<String, Exercise> merged = {};

    for (final ex in exercises) {
      final cleanedName = cleanExerciseName(ex.name);
      final key = canonicalExerciseKey(cleanedName);
      if (key.isEmpty || key == 'bài tập' || key == 'exercise') continue;

      final normalizedEx = Exercise(
        id: ex.id,
        name: cleanedName,
        vietnameseName: (ex.vietnameseName != null && ex.vietnameseName!.trim().isNotEmpty)
            ? ex.vietnameseName!.trim()
            : inferVietnameseName(cleanedName),
        primaryMuscle: (ex.primaryMuscle.trim().isNotEmpty && ex.primaryMuscle != 'Toàn thân')
            ? ex.primaryMuscle.trim()
            : inferMuscleGroup(cleanedName),
        secondaryMuscles: ex.secondaryMuscles,
        equipment: (ex.equipment.trim().isNotEmpty && ex.equipment != 'Khác')
            ? ex.equipment.trim()
            : inferEquipment(cleanedName),
        category: ex.category.trim().isNotEmpty
            ? ex.category.trim()
            : inferCategory(cleanedName),
      );

      final existing = merged[key];
      if (existing == null) {
        merged[key] = normalizedEx;
      } else {
        merged[key] = _pickRicherExercise(existing, normalizedEx);
      }
    }

    return merged.values.toList();
  }

  static Exercise _pickRicherExercise(Exercise a, Exercise b) {
    final aIsLearned = a.id.startsWith('learned_');
    final bIsLearned = b.id.startsWith('learned_');

    // Ưu tiên bản ghi gốc từ seed/custom hơn bản ghi tự học (learned_)
    final Exercise primary;
    final Exercise secondary;
    if (aIsLearned && !bIsLearned) {
      primary = b;
      secondary = a;
    } else {
      primary = a;
      secondary = b;
    }

    final vn = (primary.vietnameseName != null &&
            primary.vietnameseName!.trim().isNotEmpty)
        ? primary.vietnameseName
        : secondary.vietnameseName;

    final sec = <String>{
      ...primary.secondaryMuscles,
      ...secondary.secondaryMuscles,
    }.toList();
    final equip =
        primary.equipment != 'Khác' ? primary.equipment : secondary.equipment;
    final muscle = primary.primaryMuscle != 'Toàn thân'
        ? primary.primaryMuscle
        : secondary.primaryMuscle;

    return Exercise(
      id: primary.id,
      name: primary.name,
      vietnameseName: vn,
      primaryMuscle: muscle,
      secondaryMuscles: sec,
      equipment: equip,
      category: primary.category,
    );
  }

  /// Suy luận nhóm cơ chính xác theo giải phẫu thể hình & powerlifting
  static String inferMuscleGroup(String name) {
    final canonical = cleanExerciseName(name);
    final lower = canonical.toLowerCase();

    // 1. Nhóm cơ Chân / Mông / Đùi (Legs & Glutes)
    if (lower.contains('squat') ||
        lower.contains('deadlift') ||
        lower.contains('lunge') ||
        lower.contains('leg curl') ||
        lower.contains('leg extension') ||
        lower.contains('leg press') ||
        lower.contains('hip thrust') ||
        lower.contains('hip abduction') ||
        lower.contains('hip adduction') ||
        lower.contains('calf') ||
        lower.contains('calves') ||
        lower.contains('chân') ||
        lower.contains('đùi') ||
        lower.contains('mông') ||
        lower.contains('bắp chân')) {
      return 'Chân';
    }

    // 2. Nhóm cơ Ngực (Chest)
    if (lower.contains('bench press') ||
        lower.contains('chest press') ||
        lower.contains('chest fly') ||
        lower.contains('pec deck') ||
        lower.contains('push up') ||
        lower.contains('ngực') ||
        lower.contains('pec')) {
      return 'Ngực';
    }

    // 3. Nhóm cơ Vai (Shoulders / Delts)
    if (lower.contains('shoulder') ||
        lower.contains('overhead press') ||
        lower.contains('z-press') ||
        lower.contains('military') ||
        lower.contains('face pull') ||
        lower.contains('lateral raise') ||
        lower.contains('rear delt') ||
        lower.contains('delt') ||
        lower.contains('vai') ||
        lower.contains('thruster') ||
        lower.contains('upright row')) {
      return 'Vai';
    }

    // 4. Nhóm cơ Lưng / Xô (Back & Lats)
    if (lower.contains('pull up') ||
        lower.contains('chin up') ||
        lower.contains('pulldown') ||
        lower.contains('row') ||
        lower.contains('lat ') ||
        lower.contains('lats') ||
        lower.contains('xô') ||
        lower.contains('lưng') ||
        lower.contains('hyperextension') ||
        lower.contains('shrug')) {
      return 'Lưng';
    }

    // 5. Nhóm cơ Tay (Arms: Biceps / Triceps / Forearms)
    if (lower.contains('curl') ||
        lower.contains('triceps') ||
        lower.contains('biceps') ||
        lower.contains('pushdown') ||
        lower.contains('skull') ||
        lower.contains('dips') ||
        lower.contains('tay') ||
        lower.contains('cẳng tay')) {
      return 'Tay';
    }

    // 6. Nhóm cơ Bụng / Lõi (Abs & Core)
    if (lower.contains('plank') ||
        lower.contains('crunch') ||
        lower.contains('abs') ||
        lower.contains('core') ||
        lower.contains('bụng') ||
        lower.contains('wheel') ||
        lower.contains('leg raise') ||
        lower.contains('twist')) {
      return 'Bụng';
    }

    if (lower.contains('press')) {
      return 'Ngực';
    }

    return 'Toàn thân';
  }

  /// Suy luận thiết bị tập luyện
  static String inferEquipment(String name) {
    final lower = cleanExerciseName(name).toLowerCase();
    if (lower.contains('smith')) return 'Smith Machine';
    if (lower.contains('dumbbell') || lower.contains('tạ đơn')) {
      return 'Dumbbell';
    }
    if (lower.contains('kettlebell')) return 'Kettlebell';
    if (lower.contains('ez-bar')) return 'Barbell';
    if (lower.contains('barbell') ||
        lower.contains('đòn') ||
        lower.contains('deadlift') ||
        (lower.contains('squat') &&
            !lower.contains('hack') &&
            !lower.contains('smith') &&
            !lower.contains('bulgarian') &&
            !lower.contains('dumbbell'))) {
      return 'Barbell';
    }
    if (lower.contains('cable') ||
        lower.contains('cáp') ||
        lower.contains('rope') ||
        lower.contains('pushdown') ||
        lower.contains('pulldown') && !lower.contains('machine') ||
        lower.contains('face pull') ||
        lower.contains('crossover')) {
      return 'Cable';
    }
    if (lower.contains('machine') ||
        lower.contains('máy') ||
        lower.contains('hack') ||
        lower.contains('leg press') ||
        lower.contains('extension') ||
        lower.contains('leg curl') ||
        lower.contains('pec deck') ||
        lower.contains('abduction') ||
        lower.contains('adduction')) {
      return 'Machine';
    }
    if (lower.contains('pull up') ||
        lower.contains('chin up') ||
        lower.contains('dips') ||
        lower.contains('push up') ||
        lower.contains('plank') ||
        lower.contains('leg raise') ||
        lower.contains('bodyweight')) {
      return 'Bodyweight';
    }
    return 'Khác';
  }

  /// Suy luận thể loại bài tập (Compound vs Isolation vs Unilateral vs Core)
  static String inferCategory(String name) {
    final lower = cleanExerciseName(name).toLowerCase();
    if (lower.contains('bulgarian') ||
        lower.contains('lunge') ||
        lower.contains('single-leg') ||
        lower.contains('single-arm') ||
        lower.contains('single leg') ||
        lower.contains('single arm') ||
        lower.contains('one arm') ||
        lower.contains('one leg')) {
      return 'Unilateral';
    }
    if (lower.contains('plank') ||
        lower.contains('crunch') ||
        lower.contains('abs') ||
        lower.contains('core') ||
        lower.contains('leg raise') ||
        lower.contains('wheel') ||
        lower.contains('bụng')) {
      return 'Core';
    }
    if (lower.contains('curl') ||
        lower.contains('extension') && !lower.contains('back hyperextension') ||
        lower.contains('fly') ||
        lower.contains('raise') ||
        lower.contains('face pull') ||
        lower.contains('pushdown') ||
        lower.contains('shrug') ||
        lower.contains('calf') ||
        lower.contains('abduction') ||
        lower.contains('adduction')) {
      return 'Isolation';
    }
    return 'Compound';
  }

  /// Tạo tên tiếng Việt trực quan, thân thiện cho bài tập
  static String? inferVietnameseName(String name) {
    final lower = cleanExerciseName(name).toLowerCase();
    if (lower == 'high bar deep squat') return 'Squat sâu gánh đòn cao';
    if (lower == 'high bar back squat') return 'Squat gánh đòn cao';
    if (lower == 'low bar back squat') return 'Squat gánh đòn thấp';
    if (lower == 'barbell back squat') return 'Squat gánh tạ đòn sau lưng';
    if (lower.contains('hack squat')) return 'Squat máy nghiêng Hack';
    if (lower.contains('front squat')) return 'Squat gánh tạ trước ngực';
    if (lower.contains('bulgarian split squat')) return 'Squat một chân gác ghế Bulgaria';
    if (lower.contains('single-leg romanian deadlift')) {
      return 'Deadlift một chân đùi sau & mông';
    }
    if (lower.contains('romanian deadlift')) return 'Deadlift kiểu Romania (đùi sau & mông)';
    if (lower.contains('stiff-legged deadlift')) return 'Deadlift chân thẳng';
    if (lower.contains('conventional deadlift')) return 'Deadlift truyền thống tạ đòn';
    if (lower.contains('sumo deadlift')) return 'Deadlift thế chân rộng Sumo';
    if (lower.contains('block deadlift')) return 'Deadlift kê khối Block';
    if (lower.contains('leg curl')) return 'Móc đùi sau bằng máy';
    if (lower.contains('leg extension')) return 'Đá đùi trước bằng máy';
    if (lower.contains('leg press')) return 'Đạp đùi nghiêng 45 độ';
    if (lower.contains('hip thrust')) return 'Đẩy hông kích hoạt mông';
    if (lower.contains('hip abduction')) return 'Mở hông banh đùi ngoài';
    if (lower.contains('hip adduction')) return 'Khép hông đùi trong';
    if (lower.contains('lunge')) return 'Bước gập gối chùng chân';
    if (lower.contains('chest press machine')) return 'Đẩy ngực ngang bằng máy';
    if (lower.contains('incline smith machine bench press')) {
      return 'Đẩy ngực trên khung Smith';
    }
    if (lower.contains('incline barbell bench press')) return 'Đẩy ngực trên tạ đòn';
    if (lower.contains('incline dumbbell bench press')) return 'Đẩy ngực trên tạ đơn';
    if (lower.contains('barbell bench press')) return 'Đẩy ngực phẳng tạ đòn';
    if (lower.contains('dumbbell bench press')) return 'Đẩy ngực phẳng tạ đơn';
    if (lower.contains('dumbbell chest fly')) return 'Banh ngực tạ đơn';
    if (lower.contains('dumbbell rear delt fly')) return 'Bay vai sau tạ đơn';
    if (lower.contains('high cable fly')) return 'Ép ngực cáp từ trên cao';
    if (lower.contains('pec deck')) return 'Ép ngực máy Pec Deck';
    if (lower.contains('dumbbell press')) return 'Đẩy ngực / vai tạ đơn';
    if (lower.contains('thruster')) return 'Squat kết hợp đẩy vai Thruster';
    if (lower.contains('barbell overhead press')) return 'Đẩy vai đứng tạ đòn';
    if (lower.contains('dumbbell shoulder press')) return 'Đẩy vai tạ đơn';
    if (lower.contains('shoulder press machine')) return 'Đẩy vai bằng máy';
    if (lower.contains('barbell z-press')) return 'Đẩy vai ngồi sát sàn Z-Press';
    if (lower.contains('lateral raise')) return 'Nâng vai ngang tạ đơn';
    if (lower.contains('face pull')) return 'Kéo cáp ngang mặt cơ vai sau';
    if (lower.contains('close grip lat pulldown')) return 'Kéo xô tay hẹp';
    if (lower.contains('lat pulldown machine')) return 'Kéo xô lưng bằng máy';
    if (lower.contains('lat pulldown')) return 'Kéo xô máy cáp';
    if (lower.contains('iliac pulldown')) return 'Kéo xô góc chậu dưới';
    if (lower.contains('low lat machine row')) return 'Kéo xô máy thấp';
    if (lower.contains('pull up')) return 'Hít xà đơn';
    if (lower.contains('chin up')) return 'Hít xà đơn nắm ngửa';
    if (lower.contains('reverse grip barbell row')) return 'Chèo lưng tạ đòn nắm ngửa';
    if (lower.contains('barbell bent-over row')) return 'Chèo lưng gập thân tạ đòn';
    if (lower.contains('pendlay row')) return 'Chèo lưng Pendlay';
    if (lower.contains('single-arm dumbbell row')) return 'Chèo lưng một tay tạ đơn';
    if (lower.contains('chest supported row')) return 'Chèo tạ tựa ngực';
    if (lower.contains('wide grip seated row')) return 'Kéo cáp ngồi tay rộng';
    if (lower.contains('seated cable row')) return 'Kéo cáp ngồi';
    if (lower.contains('hyperextension')) return 'Gập lưng ghế dốc 45 độ';
    if (lower.contains('parallel bar dips')) return 'Chống xà kép';
    if (lower.contains('rope triceps pushdown')) return 'Ấn dây thừng tay sau';
    if (lower.contains('cable triceps pushdown')) return 'Ấn cáp tay sau';
    if (lower.contains('cable overhead triceps extension')) return 'Duỗi tay sau qua đầu với cáp';
    if (lower.contains('barbell biceps curl')) return 'Cuốn bắp tay trước tạ đòn';
    if (lower.contains('dumbbell biceps curl')) return 'Cuốn bắp tay trước tạ đơn';
    if (lower.contains('hammer curl')) return 'Cuốn tạ búa tay trước';
    if (lower.contains('hanging leg raise')) return 'Treo người nâng chân';
    if (lower.contains('plank with swiss ball')) return 'Plank giữ thăng bằng bóng tập';
    return null;
  }

  /// Tự động sinh ra đối tượng Exercise hoàn chỉnh từ tên bài tập thô
  static Exercise classifyExercise(String rawName, {String? fallbackMuscle}) {
    final cleaned = cleanExerciseName(rawName);
    final muscle = (fallbackMuscle != null &&
            fallbackMuscle.trim().isNotEmpty &&
            fallbackMuscle != 'Toàn thân')
        ? fallbackMuscle.trim()
        : inferMuscleGroup(cleaned);
    final equipment = inferEquipment(cleaned);
    final category = inferCategory(cleaned);
    final vietnameseName = inferVietnameseName(cleaned);

    final id =
        'learned_${cleaned.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_').replaceAll(RegExp(r'^_+|_+$'), '')}';

    return Exercise(
      id: id,
      name: cleaned,
      vietnameseName: vietnameseName,
      primaryMuscle: muscle,
      equipment: equipment,
      category: category,
      secondaryMuscles: _getSecondaryMuscles(muscle, cleaned),
    );
  }

  static List<String> _getSecondaryMuscles(String primaryMuscle, String name) {
    final lower = name.toLowerCase();
    if (primaryMuscle == 'Chân') {
      if (lower.contains('squat')) return ['Lưng', 'Bụng'];
      if (lower.contains('deadlift')) return ['Lưng', 'Cẳng tay'];
    } else if (primaryMuscle == 'Ngực') {
      return ['Vai', 'Tay'];
    } else if (primaryMuscle == 'Lưng') {
      return ['Tay', 'Vai'];
    } else if (primaryMuscle == 'Vai') {
      return ['Tay', 'Ngực'];
    }
    return [];
  }
}
