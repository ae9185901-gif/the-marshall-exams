// The Marshall — browser-side Supabase bootstrap.
// Only the public publishable key belongs in this file. Never add service_role/secret keys.
(() => {
  const SUPABASE_URL = 'https://aygtkilpdhwxbedrfhsp.supabase.co';
  const SUPABASE_PUBLISHABLE_KEY = 'sb_publishable_KsTqYwg6TYA32Oe0e-0U_A_d1eeDA6N';

  const validConfig =
    SUPABASE_URL.startsWith('https://') &&
    !SUPABASE_URL.includes('PASTE_') &&
    SUPABASE_PUBLISHABLE_KEY.startsWith('sb_publishable_');

  function hasSdk() {
    return !!(window.supabase && typeof window.supabase.createClient === 'function');
  }

  function loadSdk(src) {
    return new Promise((resolve, reject) => {
      const script = document.createElement('script');
      script.src = src;
      script.crossOrigin = 'anonymous';
      script.onload = () => hasSdk()
        ? resolve()
        : reject(new Error('تم تحميل الملف لكن مكتبة Supabase لم تظهر.'));
      script.onerror = () => reject(new Error('فشل تحميل المكتبة من ' + new URL(src).hostname));
      document.head.appendChild(script);
    });
  }

  window.marshallSupabase = null;
  window.marshallSupabaseReady = (async () => {
    if (!validConfig) {
      throw new Error('بيانات رابط المشروع أو Publishable Key غير مكتملة.');
    }

    const cdnSources = [
      'https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2.121.0/dist/umd/supabase.js',
      'https://unpkg.com/@supabase/supabase-js@2.121.0/dist/umd/supabase.js',
      'https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2'
    ];

    let lastError = null;
    for (const src of cdnSources) {
      if (hasSdk()) break;
      try { await loadSdk(src); }
      catch (error) { lastError = error; }
    }

    if (!hasSdk()) {
      throw new Error('تعذر تحميل مكتبة Supabase من مصادرها الاحتياطية. تحقق من اتصال الإنترنت أو جرّب تعطيل مانع الإعلانات مؤقتًا.' + (lastError ? ' (' + lastError.message + ')' : ''));
    }

    const client = window.supabase.createClient(SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY);
    window.marshallSupabase = client;
    return client;
  })();

  window.marshallSupabaseReady.catch(error => {
    window.marshallSupabaseError = error;
    console.error('[The Marshall] Supabase initialization failed:', error);
  });
})();