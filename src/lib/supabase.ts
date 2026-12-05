import { createServerClient } from "@supabase/ssr";
import { cookies } from "next/headers";
import { getSupabaseConfig, validateSupabaseConfig } from "./supabase-config";

export async function supabase(writable = false) {
  const store = await cookies();
  const config = getSupabaseConfig();
  const error = validateSupabaseConfig(config);
  const { url, key } = config;
  if (error || !url || !key) throw new Error(error ?? "Supabase configuration is unavailable.");

  return createServerClient(url, key, {
    cookies: {
      getAll: () => store.getAll(),
      setAll: (values) => {
        if (!writable) return;
        for (const { name, value, options } of values) store.set(name, value, options);
      },
    },
  });
}
