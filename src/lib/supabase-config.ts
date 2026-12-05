export function getSupabaseConfig() {
  return {
    url: process.env.SUPABASE_URL?.trim() || process.env.NEXT_PUBLIC_SUPABASE_URL?.trim(),
    key: process.env.SUPABASE_PUBLISHABLE_KEY?.trim() || process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY?.trim(),
  };
}

export function validateSupabaseConfig({ url, key }: ReturnType<typeof getSupabaseConfig>) {
  if (!url || !key) {
    const missing = [!url && "project URL", !key && "publishable key"].filter(Boolean).join(" and ");
    return `Supabase configuration is missing the ${missing}.`;
  }

  try {
    if (new URL(url).protocol !== "https:") return "Supabase project URL must use HTTPS.";
  } catch {
    return "Supabase project URL is invalid.";
  }

  return null;
}
