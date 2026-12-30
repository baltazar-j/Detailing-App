import { type FormEvent, useState } from 'react';
import { openedFromBadLink, sendSignInLink } from '../data/auth.ts';

type Status = 'idle' | 'sending' | 'sent' | 'failed';

export function SignInScreen() {
  const [email, setEmail] = useState('');
  const [status, setStatus] = useState<Status>('idle');

  async function handleSubmit(event: FormEvent) {
    event.preventDefault();
    setStatus('sending');
    try {
      await sendSignInLink(email.trim());
      setStatus('sent');
    } catch {
      setStatus('failed');
    }
  }

  return (
    <main className="mx-auto flex min-h-dvh max-w-sm flex-col justify-center gap-6 p-6">
      <h1 className="text-4xl font-bold">Detaily</h1>
      {status === 'sent' ? (
        <div role="status" className="space-y-4">
          <p>
            We sent a sign-in link to <strong>{email.trim()}</strong>. Open it
            on this device.
          </p>
          <button
            type="button"
            onClick={() => setStatus('idle')}
            className="min-h-12 font-medium text-sky-800 underline"
          >
            Use a different email
          </button>
        </div>
      ) : (
        <form onSubmit={handleSubmit} className="flex flex-col gap-4">
          {openedFromBadLink && status === 'idle' && (
            <p role="alert" className="text-red-700">
              That link has expired or was already used. Send yourself a new
              one.
            </p>
          )}
          <label className="flex flex-col gap-1 font-medium">
            Email
            <input
              type="email"
              name="email"
              autoComplete="email"
              required
              value={email}
              onChange={(event) => setEmail(event.target.value)}
              className="min-h-12 rounded-lg border border-slate-400 bg-white px-3 text-base font-normal"
            />
          </label>
          {status === 'failed' && (
            <p role="alert" className="text-red-700">
              We couldn’t send the link. Wait a minute, then try again.
            </p>
          )}
          <button
            type="submit"
            disabled={status === 'sending'}
            className="min-h-12 rounded-lg bg-slate-900 px-4 font-medium text-white disabled:opacity-60"
          >
            {status === 'sending' ? 'Sending…' : 'Email me a sign-in link'}
          </button>
        </form>
      )}
    </main>
  );
}
