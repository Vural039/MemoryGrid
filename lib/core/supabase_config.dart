/// Connection settings of the Supabase project.
///
/// Both values are public by design and end up in every build; access to the
/// data is controlled by row level security. Never put a secret key here.
class SupabaseConfig {
  static const String url = 'https://novjmhrjerfwapbgokrq.supabase.co';
  static const String publishableKey =
      'sb_publishable_PjBQTkW02LeeAMAPth425w_x0-NS2AK';
}
