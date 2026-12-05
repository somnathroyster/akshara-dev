"use server";

import { redirect } from "next/navigation";
import { supabase } from "../lib/supabase";
import { getSupabaseConfig, validateSupabaseConfig } from "../lib/supabase-config";

export async function signIn(form: FormData) {
  const setupError = validateSupabaseConfig(getSupabaseConfig());
  if (setupError) {
    console.error(setupError);
    redirect("/sign-in?error=setup");
  }
  const email = String(form.get("email") ?? "").trim();
  const password = String(form.get("password") ?? "");
  const client = await supabase(true);
  const { error } = await client.auth.signInWithPassword({ email, password });
  if (error) redirect("/sign-in?error=credentials");
  redirect("/");
}

export async function acceptInvite(form: FormData) {
  const password = String(form.get("password") ?? "");
  const confirmation = String(form.get("confirmation") ?? "");
  if (password.length < 12 || password !== confirmation) redirect("/accept-invite?error=password");

  const client = await supabase(true);
  const { data: { user } } = await client.auth.getUser();
  if (!user) redirect("/sign-in?error=invite");

  const { error } = await client.auth.updateUser({ password });
  if (error) redirect("/accept-invite?error=update");
  redirect("/");
}

export async function signOut() {
  const client = await supabase(true);
  await client.auth.signOut({ scope: "local" });
  redirect("/sign-in");
}
