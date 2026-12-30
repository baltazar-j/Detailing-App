import { supabase } from './client.ts';

export interface SignedInUser {
  id: string;
  email: string;
}

/** True when the app was opened from a sign-in link that expired or was used. */
export const openedFromBadLink = new URLSearchParams(
  window.location.hash.slice(1),
).has('error');

/** Calls back with the current user straight away, then on every change. */
export function watchUser(
  onChange: (user: SignedInUser | null) => void,
): () => void {
  const { data } = supabase.auth.onAuthStateChange((_event, session) => {
    onChange(
      session ? { id: session.user.id, email: session.user.email ?? '' } : null,
    );
  });
  return () => data.subscription.unsubscribe();
}

export async function sendSignInLink(email: string): Promise<void> {
  const { error } = await supabase.auth.signInWithOtp({
    email,
    options: { emailRedirectTo: window.location.origin },
  });
  if (error) throw error;
}

/** Signs out on this device only. */
export async function signOut(): Promise<void> {
  const { error } = await supabase.auth.signOut({ scope: 'local' });
  if (error) throw error;
}
