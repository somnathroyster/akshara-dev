import Link from "next/link";
import { redirect } from "next/navigation";
import { supabase } from "../lib/supabase";
import { signOut } from "./actions";

export default async function Home() {
  const client = await supabase();
  const { data: { user } } = await client.auth.getUser();
  if (!user) redirect("/sign-in");

  const { data: plantations, error } = await client.from("plantations").select("id,name,currency").order("name");
  return (
    <section>
      <h1>Your plantations</h1>
      <p>{user.email}</p>
      {error && <p role="alert">Plantation access could not be loaded. Refresh to try again.</p>}
      {plantations?.length === 0 && <p>Your account is ready. The setup administrator still needs to assign your plantation access.</p>}
      {!!plantations?.length && (
        <ul className="plantation-list">
          {plantations.map((item) => (
            <li key={item.id}>
              <div><strong>{item.name}</strong> · {item.currency}</div>
              <Link className="expense-link" href={`/plantations/${item.id}/expenses`} aria-label={`Open expenses for ${item.name}`}>
                Open expenses
              </Link>
            </li>
          ))}
        </ul>
      )}
      <form action={signOut}><button>Sign out</button></form>
    </section>
  );
}
