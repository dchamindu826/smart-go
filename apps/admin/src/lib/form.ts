export type FormState = { ok?: boolean; error?: string; at?: number };

/** Turns '' into undefined so optional fields validate cleanly. */
export function formObject(form: FormData) {
  const out: Record<string, string | undefined> = {};
  for (const [k, v] of form.entries()) {
    const value = String(v).trim();
    out[k] = value === '' ? undefined : value;
  }
  return out;
}

export function firstIssue(err: { issues: { message: string }[] }) {
  return err.issues[0]?.message ?? 'Please check the form.';
}
