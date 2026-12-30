import { useState } from 'react';
import { type SignedInUser, signOut } from '../data/auth.ts';

export function TodayScreen({ user }: { user: SignedInUser }) {
  const [failed, setFailed] = useState(false);

  async function handleSignOut() {
    setFailed(false);
    try {
      await signOut();
    } catch {
      setFailed(true);
    }
  }

  return (
    <main className="mx-auto flex min-h-dvh max-w-lg flex-col gap-6 p-6">
      <h1 className="text-3xl font-bold">Today</h1>
      <p className="text-slate-600">No jobs yet.</p>
      <footer className="mt-auto">
        <p className="text-sm break-words text-slate-600">
          Signed in as {user.email}
        </p>
        {failed && (
          <p role="alert" className="text-red-700">
            Sign-out didn’t work. Try again.
          </p>
        )}
        <button
          type="button"
          onClick={handleSignOut}
          className="min-h-12 font-medium text-sky-800 underline"
        >
          Sign out
        </button>
      </footer>
    </main>
  );
}
