import { createServerClient } from "@supabase/ssr";
import { NextRequest, NextResponse } from "next/server";
import { getSupabaseConfig, validateSupabaseConfig } from "./lib/supabase-config";

export async function proxy(request: NextRequest) {
  let response = NextResponse.next({ request });
  const config = getSupabaseConfig();
  const { url, key } = config;
  const error = validateSupabaseConfig(config);
  if (error || !url || !key) {
    console.error(error);
    return NextResponse.redirect(new URL("/sign-in?error=setup", request.url));
  }

  const client = createServerClient(url, key, {
    cookies: {
      getAll: () => request.cookies.getAll(),
      setAll: (values) => {
        for (const { name, value } of values) request.cookies.set(name, value);
        response = NextResponse.next({ request });
        for (const { name, value, options } of values) response.cookies.set(name, value, options);
      },
    },
  });

  await client.auth.getUser();
  return response;
}

export const config = { matcher: ["/", "/accept-invite", "/plantations/:path*"] };
