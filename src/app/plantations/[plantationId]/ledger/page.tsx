import Link from "next/link";
import { notFound, redirect } from "next/navigation";
import { supabase } from "../../../../lib/supabase";

type Journal = {
  id: string;
  posting_number: number;
  entry_date: string;
  description: string;
  currency: string;
  journal_lines: {
    line_number: number;
    debit: number;
    credit: number;
    gl_accounts: { code: string; name: string } | null;
  }[];
};

export default async function Ledger({ params }: { params: Promise<{ plantationId: string }> }) {
  const { plantationId } = await params;
  if (!/^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(plantationId)) notFound();

  const client = await supabase();
  const { data: { user } } = await client.auth.getUser();
  if (!user) redirect("/sign-in");
  const { data: member, error: membershipError } = await client.from("plantation_members")
    .select("role").eq("plantation_id", plantationId).eq("user_id", user.id).maybeSingle();
  if (membershipError || !member || !["owner", "accountant"].includes(member.role)) notFound();

  const { data: journals, error } = await client.from("journal_entries")
    .select("id,posting_number,entry_date,description,currency,journal_lines(line_number,debit,credit,gl_accounts(code,name))")
    .eq("plantation_id", plantationId).order("posting_number", { ascending: false }).limit(50).overrideTypes<Journal[], { merge: false }>();

  return (
    <section>
      <Link href={`/plantations/${plantationId}/expenses`}>Expenses</Link>
      <h1>Posted journals</h1>
      {error && <p role="alert">Posted journals could not be loaded.</p>}
      {journals?.length === 0 && <p>No posted journals yet.</p>}
      <ul className="review-list">{journals?.map((entry) => {
        const format = new Intl.NumberFormat("en-IN", { style: "currency", currency: entry.currency });
        return (
          <li key={entry.id}>
            <h2>{entry.description}</h2>
            <p>Journal {entry.posting_number} · {entry.entry_date}</p>
            <table className="journal-table">
              <thead><tr><th scope="col">Account</th><th scope="col">Debit</th><th scope="col">Credit</th></tr></thead>
              <tbody>{entry.journal_lines.toSorted((a, b) => a.line_number - b.line_number).map((line) => (
                <tr key={line.line_number}>
                  <td>{line.gl_accounts?.code} {line.gl_accounts?.name}</td>
                  <td>{line.debit ? format.format(line.debit) : "—"}</td>
                  <td>{line.credit ? format.format(line.credit) : "—"}</td>
                </tr>
              ))}</tbody>
            </table>
          </li>
        );
      })}</ul>
    </section>
  );
}
