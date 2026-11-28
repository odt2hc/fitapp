import 'package:flutter_test/flutter_test.dart';
import 'package:fitapp/models/workout_session.dart';

void main() {
  test('Test delete week and re-index subsequent weeks correctly', () {
    final s1 = WorkoutSession(
      id: 's1',
      weekNumber: 1,
      sessionNumber: 1,
      dayOfWeek: 'T2',
      exercises: [],
    );
    final s2 = WorkoutSession(
      id: 's2',
      weekNumber: 2,
      sessionNumber: 1,
      dayOfWeek: 'T2',
      exercises: [],
    );
    final s3 = WorkoutSession(
      id: 's3',
      weekNumber: 3,
      sessionNumber: 1,
      dayOfWeek: 'T2',
      exercises: [],
    );
    final s4 = WorkoutSession(
      id: 's4',
      weekNumber: 4,
      sessionNumber: 1,
      dayOfWeek: 'T2',
      exercises: [],
    );

    final allSessions = [s1, s2, s3, s4];
    const weekToDelete = 2;

    final remaining = <WorkoutSession>[];
    for (final s in allSessions) {
      if (s.weekNumber == weekToDelete) {
        continue;
      } else if (s.weekNumber > weekToDelete) {
        remaining.add(s.copyWith(weekNumber: s.weekNumber - 1));
      } else {
        remaining.add(s);
      }
    }

    expect(remaining.length, 3);
    expect(remaining[0].id, 's1');
    expect(remaining[0].weekNumber, 1);
    expect(remaining[1].id, 's3');
    expect(remaining[1].weekNumber, 2); // Week 3 shifted to Week 2
    expect(remaining[2].id, 's4');
    expect(remaining[2].weekNumber, 3); // Week 4 shifted to Week 3
  });
}
