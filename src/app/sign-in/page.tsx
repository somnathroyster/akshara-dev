import { signIn } from "../actions";

const errors: Record<string, string> = {
  invite: "This invitation is invalid or expired. Ask your administrator for a new link.",
  setup: "Akshara Ledger sign-in is temporarily unavailable. Ask your administrator to check the staging configuration.",
  credentials: "Sign-in failed. Check your email and password.",
};

export default async function SignIn({ searchParams }: { searchParams: Promise<{ error?: string }> }) {
  const { error } = await searchParams;
  return (
    <section>
      <h1>Sign in</h1>
      {error && Object.hasOwn(errors, error) && <p role="alert">{errors[error]}</p>}
      {error !== "setup" && <form action={signIn}>
        <label>Email <input name="email" type="email" required autoComplete="username" /></label>
        <label>Password <input name="password" type="password" required autoComplete="current-password" /></label>
        <button>Sign in</button>
      </form>}
    </section>
  );
}
