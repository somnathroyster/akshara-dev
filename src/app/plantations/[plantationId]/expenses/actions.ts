"use server";

import { redirect } from "next/navigation";
import { supabase } from "../../../../lib/supabase";

const uuid = /^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i;
const methods = ["cash", "bank_transfer", "card", "credit", "other"];
const receiptTypes = ["application/pdf", "image/jpeg", "image/png", "image/webp"];

export async function saveExpense(plantationId: string, expenseId: string | null, version: number | null, form: FormData) {
  if (!uuid.test(plantationId) || (expenseId && !uuid.test(expenseId))) redirect("/");
  const path = `/plantations/${plantationId}/expenses`;
  const edit = expenseId ? `&edit=${expenseId}` : "";
  const expense_date = String(form.get("date") ?? "");
  const category_id = String(form.get("category") ?? "");
  const cost_center_id = String(form.get("costCenter") ?? "") || null;
  const amount = String(form.get("amount") ?? "").trim();
  const description = String(form.get("description") ?? "").trim();
  const payment_method = String(form.get("payment") ?? "");
  const receipt = form.get("receipt");
  const hasReceipt = receipt instanceof File && receipt.size > 0;

  if (!/^\d{4}-\d{2}-\d{2}$/.test(expense_date) || !uuid.test(category_id) || (cost_center_id !== null && !uuid.test(cost_center_id))
    || !/^\d{1,13}(\.\d{1,2})?$/.test(amount) || !/[1-9]/.test(amount)
    || !description || description.length > 2000 || !methods.includes(payment_method)) {
    redirect(`${path}?notice=invalid${edit}`);
  }
  if (hasReceipt && (receipt.size > 4 * 1024 * 1024 || !receiptTypes.includes(receipt.type))) {
    redirect(`${path}?notice=file${edit}`);
  }

  const client = await supabase(true);
  const { data: { user } } = await client.auth.getUser();
  if (!user) redirect("/sign-in");

  const fields = { expense_date, category_id, cost_center_id, amount, description, payment_method };
  const result = expenseId
    ? await client.from("expenses").update(fields).eq("plantation_id", plantationId).eq("id", expenseId)
      .eq("created_by", user.id).eq("status", "draft").eq("version", version).select("id").maybeSingle()
    : await client.from("expenses").insert({ ...fields, plantation_id: plantationId }).select("id").single();
  if (result.error) redirect(`${path}?notice=failed${edit}`);
  if (!result.data) redirect(`${path}?notice=stale${edit}`);

  if (hasReceipt) {
    const { error } = await client.storage.from("expense-receipts").upload(
      `${plantationId}/${result.data.id}/receipt`, receipt, { upsert: true, contentType: receipt.type },
    );
    if (error) redirect(`${path}?notice=receipt&edit=${result.data.id}`);
  }
  redirect(`${path}?notice=saved`);
}

export async function submitExpense(plantationId: string, expenseId: string, version: number) {
  if (!uuid.test(plantationId) || !uuid.test(expenseId) || !Number.isInteger(version)) redirect("/");
  const path = `/plantations/${plantationId}/expenses`;
  const client = await supabase(true);
  const { data: { user } } = await client.auth.getUser();
  if (!user) redirect("/sign-in");

  const { error } = await client.rpc("submit_expense", {
    p_plantation_id: plantationId,
    p_expense_id: expenseId,
    p_version: version,
  });
  if (error) {
    const reasons = ["stale", "category", "cost-center", "rule", "reviewers"];
    const notice = reasons.includes(error.details) ? error.details : "submit-failed";
    redirect(`${path}?notice=${notice}&edit=${expenseId}`);
  }
  redirect(`${path}?notice=submitted`);
}
