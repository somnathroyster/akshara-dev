import { NextRequest, NextResponse } from "next/server";
import { supabase } from "../../../lib/supabase";
import { getSupabaseConfig, validateSupabaseConfig } from "../../../lib/supabase-config";

export async function GET(request: NextRequest) {
  const tokenHash = request.nextUrl.searchParams.get("token_hash");
  const type = request.nextUrl.searchParams.get("type");
  if (tokenHash && type === "invite") {
    const setupError = validateSupabaseConfig(getSupabaseConfig());
    if (setupError) {
      console.error(setupError);
      return NextResponse.redirect(new URL("/sign-in?error=setup", request.url));
    }
    const client = await supabase(true);
    const { error } = await client.auth.verifyOtp({ token_hash: tokenHash, type: "invite" });
    if (!error) return NextResponse.redirect(new URL("/accept-invite", request.url));
  }
  return NextResponse.redirect(new URL("/sign-in?error=invite", request.url));
}
