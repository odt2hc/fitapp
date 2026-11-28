import '../../models/exercise.dart';

/// Thuật toán chuyên sâu phân loại, chuẩn hoá và tự động học bài tập (Exercise Learning Engine)
/// Tự động trích xuất các bài tập từ file Excel của HLV/PT và đưa vào Thư Viện Bài Tập chuẩn.
class ExerciseClassifier {
  /// Chuẩn hoá tên bài tập (viết hoa chữ cái đầu, sửa lỗi gõ phổ biến của PT)
  static String cleanExerciseName(String raw) {
    var name = raw.trim();
    if (name.isEmpty) return 'Bài tập';

    // Thay thế các từ viết tắt / lỗi chính tả thường gặp trong log của PT
    final replacements = <String, String>{
      r'\bpush down\b': 'Pushdown',
      r'\bpull down\b': 'Pulldown',
      r'\btricept\b': 'Triceps',
      r'\btricep\b': 'Triceps',
      r'\bbicep\b': 'Biceps',
      r'\bthurster\b': 'Thruster',
      r'\bthurst\b': 'Thrust',
      r'\bleg curt\b': 'Leg Curl',
      r'\bbsmith\b': 'Smith Machine',
      r'\binc\b': 'Incline',
      r'\bbb\b': 'Barbell',
      r'\bdb\b': 'Dumbbell',
      r'\batg\b': 'ATG',
      r'\bhb\b': 'High Bar',
    };

    for (final entry in replacements.entries) {
      name = name.replaceAll(RegExp(entry.key, caseSensitive: false), entry.value);
    }

    // Xử lý các bài viết tắt đặc biệt
    final trimmedLower = name.trim().toLowerCase();
    if (trimmedLower == 'bss' || trimmedLower == 'bbs') {
      return 'Bulgarian Split Squat (BSS)';
    }
    if (trimmedLower == 'rdl') {
      return 'Romanian Deadlift (RDL)';
    }
    if (trimmedLower == 'dl') {
      return 'Deadlift';
    }
    if (trimmedLower == 'bp') {
      return 'Bench Press';
    }
    if (trimmedLower == 'ohp') {
      return 'Overhead Press (OHP)';
    }

    // Title Case cho các từ
    final words = name.split(RegExp(r'\s+'));
    final formattedWords = words.map((w) {
      if (w.isEmpty) return '';
      final upper = w.toUpperCase();
      if (upper == 'ATG' || upper == 'HB' || upper == 'DB' || upper == 'BB' ||
          upper == 'RDL' || upper == 'DL' || upper == 'BSS' || upper == 'OHP' ||
          upper == 'SL' || upper == 'SM') {
        return upper;
      }
      return w[0].toUpperCase() + w.substring(1).toLowerCase();
    }).toList();

    return formattedWords.join(' ').trim();
  }

  /// Suy luận nhóm cơ chính xác theo giải phẫu thể hình & powerlifting
  static String inferMuscleGroup(String name) {
    final lower = name.toLowerCase();
    
    // 1. Nhóm cơ Chân / Mông / Đùi (Legs & Glutes)
    if (lower.contains('squat') || lower.contains('rdl') || lower.contains('deadlift') ||
        lower.contains(' dl') || lower.startsWith('dl') || lower.contains('lunge') ||
        lower.contains('leg') || lower.contains('bss') || lower.contains('bbs') ||
        lower.contains('bulgarian') || lower.contains('hack') || lower.contains('hip thrust') ||
        lower.contains('hip thurst') || lower.contains('calf') ||
        lower.contains('calves') || lower.contains('abd') || lower.contains('add') ||
        lower.contains('chân') || lower.contains('đùi') || lower.contains('mông') ||
        lower.contains('bắp chân')) {
      return 'Chân';
    }

    // 2. Nhóm cơ Ngực (Chest)
    if (lower.contains('bench') || lower.contains(' bp') || lower.startsWith('bp') ||
        lower.contains('chest') || lower.contains('fly') || lower.contains('push up') ||
        lower.contains('incline') || lower.contains('decline') || lower.contains('ngực') ||
        lower.contains('pec') || lower.contains('dip')) {
      return 'Ngực';
    }

    // 3. Nhóm cơ Vai (Shoulders / Delts)
    if (lower.contains('shoulder') || lower.contains('ohp') || lower.contains('overhead') ||
        lower.contains('military') || lower.contains('facepull') || lower.contains('face pull') ||
        lower.contains('lateral') || lower.contains('delt') || lower.contains('vai') ||
        lower.contains('thruster') || lower.contains('thurster') || lower.contains('upright row')) {
      return 'Vai';
    }

    // 4. Nhóm cơ Lưng / Xô (Back & Lats)
    if (lower.contains('pull up') || lower.contains('chin up') || lower.contains('pulldown') ||
        lower.contains('pull down') || lower.contains('row') || lower.contains('lat ') ||
        lower.contains('lats') || lower.contains('xô') || lower.contains('lưng') ||
        lower.contains('hyperextension') || lower.contains('back ext') || lower.contains('shrug')) {
      return 'Lưng';
    }

    // 5. Nhóm cơ Tay (Arms: Biceps / Triceps / Forearms)
    if (lower.contains('curl') || lower.contains('tricep') || lower.contains('bicep') ||
        lower.contains('push down') || lower.contains('pushdown') || lower.contains('skull') ||
        lower.contains('tay') || lower.contains('cẳng tay')) {
      return 'Tay';
    }

    // 6. Nhóm cơ Bụng / Lõi (Abs & Core)
    if (lower.contains('plank') || lower.contains('crunch') || lower.contains('abs') ||
        lower.contains('core') || lower.contains('bụng') || lower.contains('wheel') ||
        lower.contains('leg raise') || lower.contains('twist')) {
      return 'Bụng';
    }

    return 'Toàn thân';
  }

  /// Suy luận thiết bị tập luyện
  static String inferEquipment(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('smith')) return 'Smith Machine';
    if (lower.contains('dumbbell') || lower.contains('db ') || lower.startsWith('db') || lower.contains('tạ đơn')) {
      return 'Dumbbell';
    }
    if (lower.contains('barbell') || lower.contains('bb ') || lower.startsWith('bb') || lower.contains('đòn') ||
        lower.contains('atg') || lower.contains('squat') && !lower.contains('hack') && !lower.contains('smith')) {
      return 'Barbell';
    }
    if (lower.contains('cable') || lower.contains('cáp') || lower.contains('rope') ||
        lower.contains('pushdown') || lower.contains('push down') || lower.contains('pulldown') ||
        lower.contains('pull down') || lower.contains('facepull') || lower.contains('face pull') ||
        lower.contains('crossover')) {
      return 'Cable';
    }
    if (lower.contains('machine') || lower.contains('máy') || lower.contains('hack') ||
        lower.contains('leg press') || lower.contains('extension') || lower.contains('curl machine')) {
      return 'Machine';
    }
    if (lower.contains('pull up') || lower.contains('chin up') || lower.contains('dip') ||
        lower.contains('push up') || lower.contains('plank') || lower.contains('bodyweight') ||
        lower.contains('bw')) {
      return 'Bodyweight';
    }
    return 'Khác';
  }

  /// Suy luận thể loại bài tập (Compound vs Isolation vs Unilateral vs Core)
  static String inferCategory(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('bss') || lower.contains('bulgarian') || lower.contains('lunge') ||
        lower.contains('single') || lower.contains('one arm') || lower.contains('one leg')) {
      return 'Unilateral';
    }
    if (lower.contains('plank') || lower.contains('crunch') || lower.contains('abs') ||
        lower.contains('core') || lower.contains('bụng')) {
      return 'Core';
    }
    if (lower.contains('curl') || lower.contains('extension') || lower.contains('fly') ||
        lower.contains('raise') || lower.contains('facepull') || lower.contains('face pull') ||
        lower.contains('shrug') || lower.contains('calf')) {
      return 'Isolation';
    }
    return 'Compound';
  }

  /// Tạo tên tiếng Việt trực quan, thân thiện cho bài tập
  static String? inferVietnameseName(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('atg') || lower.contains('hb atg squat')) return 'Squat sâu chuẩn High-Bar ATG';
    if (lower.contains('hack squat')) return 'Đạp đùi máy nghiêng (Hack Squat)';
    if (lower.contains('front squat')) return 'Squat gánh tạ trước ngực';
    if (lower.contains('bulgarian') || lower.contains('bss')) return 'Squat 1 chân gác ghế (BSS)';
    if (lower.contains('rdl') || lower.contains('romanian deadlift')) return 'Deadlift đùi sau & mông (RDL)';
    if (lower.contains('leg curl') || lower.contains('leg curt')) return 'Móc đùi sau bằng máy';
    if (lower.contains('leg extension')) return 'Đá đùi trước bằng máy';
    if (lower.contains('bench press machine')) return 'Đẩy ngực ngang bằng máy';
    if (lower.contains('incline') && lower.contains('smith')) return 'Đẩy ngực trên khung Smith';
    if (lower.contains('db fly') || lower.contains('dumbbell fly')) return 'Banh ngực tạ đơn';
    if (lower.contains('db press') || lower.contains('dumbbell press')) return 'Đẩy ngực / vai tạ đơn';
    if (lower.contains('thruster')) return 'Squat kết hợp đẩy vai (Thruster)';
    if (lower.contains('lat pulldown') || lower.contains('lat pull down')) return 'Kéo xô lưng rộng';
    if (lower.contains('pull down machine')) return 'Kéo xô lưng bằng máy';
    if (lower.contains('close grip pull down')) return 'Kéo xô tay hẹp';
    if (lower.contains('low lat')) return 'Kéo xô lưng dưới bằng máy';
    if (lower.contains('pull up')) return 'Hít xà đơn';
    if (lower.contains('facepull') || lower.contains('face pull')) return 'Kéo cáp cơ vai sau';
    if (lower.contains('triceps pushdown') || lower.contains('tricept push down')) return 'Ấn cáp cơ tay sau';
    if (lower.contains('triceps rope') || lower.contains('rope down')) return 'Ấn dây thừng cơ tay sau';
    if (lower.contains('hammer curl')) return 'Cuốn tạ búa cơ tay trước';
    if (lower.contains('reverse grip row')) return 'Chèo lưng đòn tạ ngửa tay';
    if (lower.contains('shoulder press')) return 'Đẩy vai bằng máy';
    if (lower.contains('hyperextension')) return 'Gập lưng ghế dốc 45°';
    if (lower.contains('deadlift') || lower == 'dl') return 'Kéo tạ đòn Deadlift';
    if (lower.contains('lunge')) return 'Chùng chân bước tới (Lunge)';
    return null;
  }

  /// Tự động sinh ra đối tượng Exercise hoàn chỉnh từ tên bài tập thô
  static Exercise classifyExercise(String rawName, {String? fallbackMuscle}) {
    final cleaned = cleanExerciseName(rawName);
    final muscle = (fallbackMuscle != null && fallbackMuscle.trim().isNotEmpty && fallbackMuscle != 'Toàn thân')
        ? fallbackMuscle.trim()
        : inferMuscleGroup(cleaned);
    final equipment = inferEquipment(cleaned);
    final category = inferCategory(cleaned);
    final vietnameseName = inferVietnameseName(cleaned);

    final id = 'learned_${cleaned.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '_')}';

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
      if (lower.contains('deadlift') || lower.contains('rdl')) return ['Lưng', 'Cẳng tay'];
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
