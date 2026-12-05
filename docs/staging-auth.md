# Staging authentication

Set the staging project URL and publishable key from the Supabase Connect dialog as the variables shown in `.env.example`. Use `.env.local` for local development and the hosting environment settings for staging. The app also accepts the Server tab names `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` and uses them first if both forms are present. Set only one pair. Redeploy after changing the Vercel environment variables. Install dependencies with `npm install` and run `npm run dev` locally.

Deploy the app from the `coffee-plantation` directory. Set the staging origin as the Supabase Auth Site URL and add the exact staging `/auth/confirm` URL to the redirect allowlist.

In Supabase Auth, set the Invite user email template link to:

```html
<a href="{{ .SiteURL }}/auth/confirm?token_hash={{ .TokenHash }}&amp;type=invite">Accept invitation</a>
```

Configure custom SMTP for external recipients. Send one staging invitation and verify that the recipient can click through, set a password, sign out, and sign back in. After verifying their identity, grant plantation membership using the owner provisioning SQL from the setup steps. The signed-in page should display Akshara Plantation only for active members.
