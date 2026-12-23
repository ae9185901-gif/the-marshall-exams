// The Marshall — browser-side Supabase bootstrap.
// Only the public publishable key belongs in this file. Never add service_role/secret keys.
(() => {
  const SUPABASE_URL = 'https://aygtkilpdhwxbedrfhsp.supabase.co';
  const SUPABASE_PUBLISHABLE_KEY = 'sb_publishable_KsTqYwg6TYA32Oe0e-0U_A_d1eeDA6N';

  const validConfig =
    SUPABASE_URL.startsWith('https://') &&
    !SUPABASE_URL.includes('PASTE_') &&
    SUPABASE_PUBLISHABLE_KEY.startsWith('sb_publishable_');

  window.marshallSupabase = null;
  window.marshallSupabaseReady = (async () => {
    if (!validConfig) {
      throw new Error('بيانات رابط المشروع أو Publishable Key غير مكتملة.');
    }

    // Use the documented ES module build instead of relying on a CDN-specific
    // UMD global. Some browser/CDN combinations do not expose window.supabase.
    const moduleSources = [
      'https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2/+esm',
      'https://esm.sh/@supabase/supabase-js@2'
    ];

    let sdk = null;
    let lastError = null;
    for (const source of moduleSources) {
      try {
        sdk = await import(source);
        if (sdk && typeof sdk.createClient === 'function') break;
        sdk = null;
        lastError = new Error('ملف Supabase الذي تم تحميله لا يحتوي على createClient.');
      } catch (error) {
        lastError = error;
        sdk = null;
      }
    }

    if (!sdk || typeof sdk.createClient !== 'function') {
      throw new Error(
        'تعذر تحميل مكتبة Supabase. تحقق من اتصال الإنترنت أو إعدادات حجب CDN.' +
        (lastError && lastError.message ? ' (' + lastError.message + ')' : '')
      );
    }

    const client = sdk.createClient(SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY);
    if (!client || !client.auth || typeof client.from !== 'function') {
      throw new Error('تم تحميل مكتبة Supabase لكن لم يتم إنشاء عميل صالح (auth/from غير متاحين).');
    }

    window.marshallSupabase = client;
    return client;
  })();

  // Keep initialization errors visible to the page without an unhandled rejection.
  window.marshallSupabaseReady.catch(error => {
    window.marshallSupabaseError = error;
    console.error('[The Marshall] Supabase initialization failed:', error);
  });
})();