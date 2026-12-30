import { useEffect, useState } from 'react';
import { type SignedInUser, watchUser } from '../data/auth.ts';
import { SignInScreen } from './SignInScreen.tsx';
import { TodayScreen } from './TodayScreen.tsx';

export function App() {
  // undefined until we know whether someone is signed in
  const [user, setUser] = useState<SignedInUser | null>();
  useEffect(() => watchUser(setUser), []);

  if (user === undefined) {
    return (
      <p role="status" className="p-6 text-center text-slate-600">
        Loading…
      </p>
    );
  }
  return user ? <TodayScreen user={user} /> : <SignInScreen />;
}
