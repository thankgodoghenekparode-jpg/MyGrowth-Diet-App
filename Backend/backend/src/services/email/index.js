import config from '../../config/index.js';
import { logger } from '../../lib/logger.js';

/**
 * Email provider abstraction. The default `console` adapter never sends
 * anything — it logs the message/link for local development. The `resend`
 * adapter activates when EMAIL_PROVIDER=resend and RESEND_API_KEY is set.
 */
export function verificationEmail(to, link) {
  return {
    to,
    subject: 'Verify your email — MyGrowth Diet App',
    text: `Welcome to MyGrowth Diet App (Healings Erhuvwuigho Azuike Ministry).\n\nVerify your email address by opening this link:\n${link}\n\nIf you did not create this account, you can ignore this message.`,
    html: `<p>Welcome to <strong>MyGrowth Diet App</strong> — Healings Erhuvwuigho Azuike Ministry.</p><p>Verify your email address:</p><p><a href="${link}">${link}</a></p><p>If you did not create this account, you can ignore this message.</p>`,
  };
}

export function verificationOtpEmail(to, code, minutes = 10) {
  return {
    to,
    subject: 'Your verification code — MyGrowth Diet App',
    text: `Welcome to MyGrowth Diet App (Healings Erhuvwuigho Azuike Ministry).\n\nYour email verification code is ${code}.\n\nIt expires in ${minutes} minutes. If you did not create this account, you can ignore this message.`,
    html: `<p>Welcome to <strong>MyGrowth Diet App</strong> — Healings Erhuvwuigho Azuike Ministry.</p><p>Your email verification code is <strong style="font-size:22px;letter-spacing:3px">${code}</strong>.</p><p>It expires in ${minutes} minutes.</p><p>If you did not create this account, you can ignore this message.</p>`,
    // Used only by the console adapter for local development.
    otp: code,
  };
}

export function verificationSetupEmail(to, link, code, minutes = 10) {
  return {
    to,
    subject: 'Verify your email - MyGrowth Diet App',
    text: `Welcome to MyGrowth Diet App.\n\nVerify using this link (valid for 24 hours):\n${link}\n\nOr enter this 6-digit code in the app: ${code} (valid for ${minutes} minutes).\n\nIf you did not create this account, ignore this message.`,
    html: `<p>Welcome to <strong>MyGrowth Diet App</strong>.</p><p><a href="${link}">Verify your email address</a> (valid for 24 hours).</p><p>Or enter this 6-digit code in the app: <strong style="font-size:22px;letter-spacing:3px">${code}</strong> (valid for ${minutes} minutes).</p><p>If you did not create this account, ignore this message.</p>`,
    otp: code,
  };
}

export function passwordResetEmail(to, link) {
  return {
    to,
    subject: 'Reset your password — MyGrowth Diet App',
    text: `We received a request to reset your password.\n\nOpen this link to choose a new password (valid for 60 minutes):\n${link}\n\nIf you did not request this, you can safely ignore this message.`,
    html: `<p>We received a request to reset your password.</p><p><a href="${link}">Reset your password</a> (valid for 60 minutes).</p><p>Link: ${link}</p><p>If you did not request this, you can safely ignore this message.</p>`,
  };
}

export function notificationEmail(to, title, body) {
  return {
    to,
    subject: `${title} — MyGrowth Diet App`,
    text: `${title}\n\n${body || ''}\n\n— MyGrowth Diet App, Healings Erhuvwuigho Azuike Ministry`,
    html: `<h2>${title}</h2><p>${body || ''}</p><hr/><p><em>MyGrowth Diet App — Healings Erhuvwuigho Azuike Ministry</em></p>`,
  };
}

async function sendConsole(message) {
  // Console adapter: logs the message (including codes/links) and never sends.
  logger.info(
    `[email:console] to=${message.to} subject="${message.subject}"${message.otp ? ` otp=${message.otp}` : ''}`
  );
  return { ok: true, provider: 'console' };
}

async function sendResend(message) {
  if (!config.email.resendApiKey) {
    logger.warn('[email:resend] RESEND_API_KEY not configured — email skipped');
    return { ok: false, error: 'RESEND_API_KEY not configured' };
  }
  try {
    const res = await fetch('https://api.resend.com/emails', {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${config.email.resendApiKey}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        from: config.email.from,
        to: [message.to],
        subject: message.subject,
        text: message.text,
        html: message.html,
      }),
    });
    if (!res.ok) {
      const text = await res.text();
      logger.error(`[email:resend] failed status=${res.status}`);
      return { ok: false, error: `Resend returned ${res.status}` };
    }
    return { ok: true, provider: 'resend' };
  } catch (err) {
    logger.error('[email:resend] transport error', err?.message);
    return { ok: false, error: err?.message || 'transport error' };
  }
}

async function sendBrevo(message) {
  if (!config.email.brevoApiKey) {
    logger.warn('[email:brevo] BREVO_API_KEY not configured, email skipped');
    return { ok: false, error: 'BREVO_API_KEY not configured' };
  }
  try {
    const match = /^\s*"?([^"<]*?)"?\s*<([^>]+)>\s*$/.exec(config.email.from || '');
    const sender = match
      ? { name: match[1].trim() || 'MyGrowth Diet App', email: match[2].trim() }
      : { name: 'MyGrowth Diet App', email: (config.email.from || '').trim() };
    const res = await fetch('https://api.brevo.com/v3/smtp/email', {
      method: 'POST',
      headers: {
        'api-key': config.email.brevoApiKey,
        'Content-Type': 'application/json',
        accept: 'application/json',
      },
      body: JSON.stringify({
        sender,
        to: [{ email: message.to }],
        subject: message.subject,
        textContent: message.text,
        htmlContent: message.html,
      }),
    });
    if (!res.ok) {
      logger.error(`[email:brevo] failed status=${res.status}`);
      return { ok: false, error: `Brevo returned ${res.status}` };
    }
    return { ok: true, provider: 'brevo' };
  } catch (err) {
    logger.error('[email:brevo] transport error', err?.message);
    return { ok: false, error: err?.message || 'transport error' };
  }
}
/**
 * Send an email through the configured provider.
 * @returns {{ok:boolean, provider?:string, error?:string}}
 */
export async function sendEmail(message) {
  const provider = config.email.provider;
  if (provider === 'resend') return sendResend(message);
  if (provider === 'brevo') return sendBrevo(message);
  return sendConsole(message);
}

export default {
  sendEmail,
  verificationEmail,
  verificationOtpEmail,
  verificationSetupEmail,
  passwordResetEmail,
  notificationEmail,
};
