import { NextRequest, NextResponse } from "next/server";
import { supabase } from "../../../../../lib/supabase";

const uuid = /^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i;

export async function GET(request: NextRequest, context: { params: Promise<{ plantationId: string }> }) {
  const { plantationId } = await context.params;
  const expense = request.nextUrl.searchParams.get("expense");
  if (!uuid.test(plantationId) || !expense || !uuid.test(expense)) return new Response("Receipt unavailable.", { status: 404 });

  const client = await supabase(true);
  const { data: { user } } = await client.auth.getUser();
  if (!user) return NextResponse.redirect(new URL("/sign-in", request.url));

  const { data } = await client.storage.from("expense-receipts").createSignedUrl(
    `${plantationId}/${expense}/receipt`, 60, { download: "receipt" },
  );
  if (!data) return new Response("No receipt is available for this expense.", { status: 404 });
  return NextResponse.redirect(data.signedUrl);
}
