"use server";

import { redirect } from "next/navigation";
import { supabase } from "../../../../lib/supabase";

const uuid = /^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i;

export async function reviewExpense(plantationId: string, expenseId: string, step: number, form: FormData) {
  if (!uuid.test(plantationId) || !uuid.test(expenseId) || ![1, 2].includes(step)) redirect("/");
  const path = `/plantations/${plantationId}/approvals`;
  const decision = form.get("decision");
  const comment = String(form.get("comment") ?? "").trim();
  if ((decision !== "approved" && decision !== "rejected") || comment.length > 2000 || (!comment && decision === "rejected")) {
    redirect(`${path}?notice=comment`);
  }

  const client = await supabase(true);
  const { data: { user } } = await client.auth.getUser();
  if (!user) redirect("/sign-in");

  const { data, error } = await client.rpc("review_expense", {
    p_plantation_id: plantationId,
    p_expense_id: expenseId,
    p_step: step,
    p_decision: decision,
    p_comment: comment,
  });
  if (error) {
    const reasons = ["comment", "period", "payment", "account"];
    const notice = reasons.includes(error.details) ? error.details : "unavailable";
    redirect(`${path}?notice=${notice}`);
  }
  redirect(`${path}?notice=${data === "approved" || data === "rejected" ? data : "next"}`);
}
