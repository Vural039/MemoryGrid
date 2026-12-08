import 'package:supabase_flutter/supabase_flutter.dart';

/// Whether the database refused the data itself, so that sending it again can
/// never work: invalid value (class 22), missing value or failed check.
bool isInvalidData(PostgrestException error) {
  final code = error.code ?? '';
  return code.length == 5 && code.startsWith('22') ||
      code == '23502' ||
      code == '23514';
}
