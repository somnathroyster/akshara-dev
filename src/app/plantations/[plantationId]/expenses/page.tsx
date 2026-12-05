import Link from "next/link";
import { notFound, redirect } from "next/navigation";
import { supabase } from "../../../../lib/supabase";
import { saveExpense, submitExpense } from "./actions";

const notices: Record<string, string> = {
  saved: "Draft saved.",
  submitted: "Expense submitted for approval.",
  category: "Select an active category and save before submitting.",
  "cost-center": "Save an active cost center before submitting this manager-routed expense.",
  rule: "No approval rule covers this amount. Ask an owner to check the routing setup.",
  reviewers: "There aren’t enough eligible reviewers. Ask an owner to check the approval assignments.",
  "submit-failed": "The expense could not be submitted. Try again.",
  invalid: "Check the expense fields and enter a positive amount with up to two decimal places.",
  file: "Choose a PDF, JPEG, PNG, or WebP receipt up to 4 MB.",
  failed: "The draft could not be saved. Check the category and try again.",
  stale: "This draft changed or is unavailable. Review the latest version and try again.",
  receipt: "The draft was saved. Upload the receipt again to attach it.",
};

export default async function Expenses({ params, searchParams }: {
  params: Promise<{ plantationId: string }>;
  searchParams: Promise<{ edit?: string; notice?: string }>;
}) {
  const { plantationId } = await params;
  if (!/^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(plantationId)) notFound();
  const { edit, notice } = await searchParams;
  const client = await supabase();
  const { data: { user } } = await client.auth.getUser();
  if (!user) redirect("/sign-in");

  const [plantation, categories, expenses, costCenters, requests, decisions, membership] = await Promise.all([
    client.from("plantations").select("name,currency").eq("id", plantationId).maybeSingle(),
    client.from("expense_categories").select("id,name").eq("plantation_id", plantationId).eq("is_active", true).order("name"),
    client.from("expenses").select("id,category_id,cost_center_id,expense_date,description,amount,payment_method,version,status")
      .eq("plantation_id", plantationId).eq("created_by", user.id).order("created_at", { ascending: false }),
    client.from("cost_centers").select("id,name").eq("plantation_id", plantationId).eq("is_active", true).order("name"),
    client.from("approval_requests").select("expense_id,required_roles").eq("submitted_by", user.id),
    client.from("approval_decisions").select("expense_id,step,decision,comment"),
    client.from("plantation_members").select("role").eq("plantation_id", plantationId).eq("user_id", user.id).maybeSingle(),
  ]);
  if (plantation.error || categories.error || expenses.error || costCenters.error || requests.error) {
    return <section><h1>Expenses unavailable</h1><p>Check the staging database setup or try again.</p><Link href="/">Your plantations</Link></section>;
  }
  if (!plantation.data) notFound();
  const drafts = expenses.data.filter((item) => item.status === "draft");
  const pending = expenses.data.filter((item) => item.status === "pending_approval");
  const draft = drafts.find((item) => item.id === edit);
  const path = `/plantations/${plantationId}/expenses`;
  if (edit && !draft) redirect(path);
  const action = saveExpense.bind(null, plantationId, draft?.id ?? null, draft?.version ?? null);
  const format = new Intl.NumberFormat("en-IN", { style: "currency", currency: plantation.data.currency });
  const receipt = draft && await client.storage.from("expense-receipts").createSignedUrl(
    `${plantationId}/${draft.id}/receipt`, 60, { download: "receipt" },
  );

  return (
    <section>
      <Link href="/">Your plantations</Link>
      <h1>{draft ? "Edit expense draft" : "New expense"}</h1>
      <p>{plantation.data.name}</p>
      <nav className="review-actions" aria-label="Plantation tools">
        {["owner", "manager"].includes(membership.data?.role ?? "") && <Link href={`/plantations/${plantationId}/approvals`}>Review expenses</Link>}
        {["owner", "accountant"].includes(membership.data?.role ?? "") && <Link href={`/plantations/${plantationId}/ledger`}>Posted journals</Link>}
      </nav>
      {notice && Object.hasOwn(notices, notice) && <p role={["saved", "submitted"].includes(notice) ? "status" : "alert"}>{notices[notice]}</p>}
      {!categories.data.length && !draft ? <p>Ask an owner or accountant to configure an expense category.</p> : (
        <form action={action} key={draft?.id ?? "new"}>
          <label>Expense date <input name="date" type="date" required defaultValue={draft?.expense_date} /></label>
          <label>Category
            <select name="category" required defaultValue={draft?.category_id ?? ""}>
              <option value="" disabled>Select a category</option>
              {draft && !categories.data.some((item) => item.id === draft.category_id) && (
                <option value={draft.category_id}>Current category (inactive)</option>
              )}
              {categories.data.map((item) => <option key={item.id} value={item.id}>{item.name}</option>)}
            </select>
          </label>
          <label>Cost center
            <select name="costCenter" defaultValue={draft?.cost_center_id ?? ""}>
              <option value="">Select a cost center if applicable</option>
              {draft?.cost_center_id && !costCenters.data.some((item) => item.id === draft.cost_center_id) && (
                <option value={draft.cost_center_id}>Current cost center (unavailable)</option>
              )}
              {costCenters.data.map((item) => <option key={item.id} value={item.id}>{item.name}</option>)}
            </select>
          </label>
          <label>Amount ({plantation.data.currency})
            <input name="amount" inputMode="decimal" required defaultValue={draft?.amount} />
          </label>
          <label>Description <textarea name="description" required maxLength={2000} rows={3} defaultValue={draft?.description} /></label>
          <label>Payment method
            <select name="payment" required defaultValue={draft?.payment_method ?? ""}>
              <option value="" disabled>Select a payment method</option>
              <option value="cash">Cash</option><option value="bank_transfer">Bank transfer</option>
              <option value="card">Card</option><option value="credit">On credit</option><option value="other">Other</option>
            </select>
          </label>
          {receipt && receipt.data && <a href={receipt.data.signedUrl}>Download current receipt</a>}
          <label>{receipt && receipt.data ? "Replace receipt (optional)" : "Receipt (optional)"}
            <input name="receipt" type="file" accept="application/pdf,image/jpeg,image/png,image/webp" />
            <small>PDF, JPEG, PNG, or WebP up to 4 MB.</small>
          </label>
          <button>Save draft</button>
          {draft && <Link href={path}>Start a new draft</Link>}
        </form>
      )}
      {draft && (
        <form action={submitExpense.bind(null, plantationId, draft.id, draft.version)}>
          <p>Save any edits before submitting. Submitted drafts are locked.</p>
          <button>Submit for approval</button>
        </form>
      )}
      <h2>Your drafts</h2>
      {drafts.length ? (
        <ul>{drafts.map((item) => (
          <li key={item.id}><Link href={`${path}?edit=${item.id}`}>Edit draft</Link> · {item.description} · {item.expense_date} · {format.format(item.amount)}</li>
        ))}</ul>
      ) : <p>No expense drafts yet.</p>}
      <h2>Pending approval</h2>
      {pending.length ? <ul>{pending.map((item) => {
        const route = requests.data.find((request) => request.expense_id === item.id)?.required_roles ?? [];
        return <li key={item.id}>{item.description} · {format.format(item.amount)}{route.length ? ` · ${route.join(" then ")}` : ""}</li>;
      })}</ul> : <p>No expenses pending approval.</p>}
      {decisions.error && <p role="alert">Reviewer comments could not be loaded.</p>}
      {expenses.data.some((item) => ["approved", "rejected"].includes(item.status)) && (
        <>
          <h2>Reviewed expenses</h2>
          <ul>{expenses.data.filter((item) => ["approved", "rejected"].includes(item.status)).map((item) => {
            const rejection = decisions.data?.find((row) => row.expense_id === item.id && row.decision === "rejected");
            return <li key={item.id}>{item.description} · {format.format(item.amount)} · {item.status === "approved" ? "Approved and posted" : "Rejected"}
              {rejection && <p>{rejection.comment}</p>}
            </li>;
          })}</ul>
        </>
      )}
    </section>
  );
}
