import { redirect } from "next/navigation";
import { supabase } from "../../lib/supabase";
import { acceptInvite } from "../actions";

export default async function AcceptInvite({ searchParams }: { searchParams: Promise<{ error?: string }> }) {
  const client = await supabase();
  const { data: { user } } = await client.auth.getUser();
  if (!user) redirect("/sign-in?error=invite");
  const { error } = await searchParams;

  return (
    <section>
      <h1>Set your password</h1>
      <p>Finish setting up your account for {user.email}.</p>
      {error && <p role="alert">{error === "password" ? "Enter matching passwords with at least 12 characters." : "The password could not be saved. Try another password or request a fresh invitation."}</p>}
      <form action={acceptInvite}>
        <label>New password <input name="password" type="password" required minLength={12} autoComplete="new-password" /></label>
        <label>Confirm password <input name="confirmation" type="password" required minLength={12} autoComplete="new-password" /></label>
        <button>Finish setup</button>
      </form>
    </section>
  );
}
