'use server';

import { revalidatePath } from 'next/cache';
import { eq } from 'drizzle-orm';
import { db, schema } from '@/db';
import { requireAdmin } from '@/lib/auth';

export async function setFeedbackStatus(form: FormData) {
  await requireAdmin();
  const id = Number(form.get('id'));
  const status = String(form.get('status'));
  if (!id || !['NEW', 'IN_REVIEW', 'RESOLVED'].includes(status)) return;
  await db.update(schema.feedback).set({ status: status as 'NEW' | 'IN_REVIEW' | 'RESOLVED' }).where(eq(schema.feedback.id, id));
  revalidatePath('/feedback');
  revalidatePath('/dashboard');
}
