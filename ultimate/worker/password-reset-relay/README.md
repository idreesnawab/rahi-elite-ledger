# RAHI ELITE Staging password-reset mail relay

This relay sends a six-digit reset code only to the fixed Owner address rahielitett@gmail.com. It does not read the Gmail inbox and does not use your Gmail password or App Password.

## One-time setup (Owner action required)

1. Open https://script.google.com/ while signed in to the Owner Gmail account.
2. Create a new project and replace Code.gs with the code in this folder.
3. Save, select initializeRelaySecret, and click Run. Approve the requested mail-sending permission.
4. Copy the generated secret from the execution log. Do not send it in chat or commit it to GitHub.
5. Open Project Settings → Script Properties and confirm RELAY_SECRET exists.
6. Click Deploy → New deployment → select Web app.
7. Set Execute as: Me and Who has access: Anyone, then Deploy and authorize.
8. Copy the deployed URL ending in /exec. Keep it private.

The Worker integration requires two Staging-only secrets:
- PASSWORD_RESET_RELAY_URL: the deployed /exec URL
- PASSWORD_RESET_RELAY_SECRET: the generated secret

Do not set these on the production Worker. Creating this relay alone does not enable password reset; Worker-side OTP verification and password update must also be deployed and tested.

## Security notes

- The recipient is hard-coded; the caller cannot choose another address.
- The relay accepts only the named action and a six-digit code.
- It rate-limits sends to one per minute and checks Google's remaining mail quota.
- Use only for the isolated Staging Worker until end-to-end verification passes.
