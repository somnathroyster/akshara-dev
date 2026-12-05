import Link from "next/link";
import { notFound, redirect } from "next/navigation";
import { supabase } from "../../../../lib/supabase";
import { reviewExpense } from "./actions";

const messages: Record<string, string> = {
  approved: "Expense approved and journal posted.",
  rejected: "Expense rejected. The reason was saved.",
  next: "Approval recorded. The expense is waiting for the next reviewer.",
  comment: "Enter a rejection reason. Comments can be up to 2,000 characters.",
  period: "The expense month is closed or missing. Ask an administrator to check the posting period.",
  payment: "This payment method has no posting account. Reject the expense with a reason so the submitter can create a corrected draft.",
  account: "A required posting account is missing or inactive. Ask an owner or accountant to check the chart of accounts.",
  unavailable: "This review is no longer available, or the decision could not be saved.",
};

type Review = {
  expense_id: string;
  expense_date: string;
  description: string;
  amount: number;
  currency: string;
  payment_method: string;
  category: string;
  cost_center: string | null;
  step: number;
  total_steps: number;
};

export default async function Approvals({ params, searchParams }: {
  params: Promise<{ plantationId: string }>;
  searchParams: Promise<{ notice?: string }>;
}) {
  const { plantationId } = await params;
  if (!/^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(plantationId)) notFound();
  const { notice } = await searchParams;
  const client = await supabase();
  const { data: { user } } = await client.auth.getUser();
  if (!user) redirect("/sign-in");

  const [plantation, reviews] = await Promise.all([
    client.from("plantations").select("name").eq("id", plantationId).maybeSingle(),
    client.rpc("pending_expense_reviews", { p_plantation_id: plantationId }),
  ]);
  if (!plantation.error && !plantation.data) notFound();

  return (
    <section>
      <Link href={`/plantations/${plantationId}/expenses`}>Expenses</Link>
      <h1>Review expenses</h1>
      <p>{plantation.data?.name}</p>
      {notice && Object.hasOwn(messages, notice) && (
        <p role={["approved", "rejected", "next"].includes(notice) ? "status" : "alert"}>{messages[notice]}</p>
      )}
      {plantation.error || reviews.error ? <p role="alert">The review queue could not be loaded.</p> : (
        reviews.data.length ? <ul className="review-list">{(reviews.data as Review[]).map((item) => (
          <li key={item.expense_id}>
            <h2>{item.description}</h2>
            <p>{new Intl.NumberFormat("en-IN", { style: "currency", currency: item.currency }).format(item.amount)} · {item.expense_date}</p>
            <p>{item.category}{item.cost_center ? ` · ${item.cost_center}` : ""} · {item.payment_method.replaceAll("_", " ")}</p>
            <p>Step {item.step} of {item.total_steps}</p>
            <form method="get" action={`/plantations/${plantationId}/approvals/receipt`}>
              <input type="hidden" name="expense" value={item.expense_id} />
              <button className="secondary-button">Open receipt, if attached</button>
            </form>
            <form action={reviewExpense.bind(null, plantationId, item.expense_id, item.step)}>
              <label>Comment <textarea name="comment" rows={2} maxLength={2000} /></label>
              <small>A reason is required when rejecting.</small>
              <div className="review-actions">
                <button name="decision" value="approved">Approve</button>
                <button className="secondary-button" name="decision" value="rejected">Reject</button>
              </div>
            </form>
          </li>
        ))}</ul> : <p>No expenses are waiting for your review.</p>
      )}
    </section>
  );
}
