// Public browser configuration. Use the Supabase publishable key only.
// NEVER put the service_role/secret key in this file or in GitHub.
(() => {
  const SUPABASE_URL = 'https://aygtkilpdhwxbedrfhsp.supabase.co';
  const SUPABASE_PUBLISHABLE_KEY = 'sb_publishable_KsTqYwg6TYA32Oe0e-0U_A_d1eeDA6N';
  const ready = SUPABASE_URL.startsWith('https://') &&
    !SUPABASE_URL.includes('PASTE_') &&
    SUPABASE_PUBLISHABLE_KEY.length > 20 &&
    !SUPABASE_PUBLISHABLE_KEY.includes('PASTE_');

  window.marshallSupabase = ready && window.supabase?.createClient
    ? window.supabase.createClient(SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY)
    : null;
})();