import 'dart:math';

class UserIdGenerator {
  static String generate() {
    final random = Random.secure();

    final number = random.nextInt(900000) + 100000;

    return 'EVG-$number';
  }
}
