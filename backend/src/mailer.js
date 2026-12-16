import nodemailer from 'nodemailer';

const EMAIL_REGEX = /^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$/;

export function isValidEmailAddress(value) {
  return EMAIL_REGEX.test(String(value ?? '').trim());
}

export function isEmailConfigured(env = process.env) {
  const brevoKey = String(env.BREVO_API_KEY ?? '').trim();
  if (brevoKey.length > 0) return true;
  const smtpUser = String(env.SMTP_USER ?? '').trim();
  const smtpPass = String(env.SMTP_PASS ?? '').trim();
  return smtpUser.length > 0 && smtpPass.length > 0;
}

function escapeHtml(text) {
  return String(text ?? '')
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&#39;');
}

function formatReadableDate(iso) {
  const d = new Date(String(iso ?? ''));
  if (Number.isNaN(d.getTime())) return String(iso ?? '');
  return d.toLocaleString('en-IN', {
    dateStyle: 'medium',
    timeStyle: 'short',
    timeZone: 'Asia/Kolkata',
  });
}

export function buildReminderEmailContent({ recipientName, reminder, slot }) {
  const title = String(reminder.title ?? 'Scheduled Reminder').trim();
  const category =
    reminder.category === 'custom' && reminder.customCategoryName
      ? String(reminder.customCategoryName)
      : String(reminder.category ?? 'Reminder');
  const dueText = formatReadableDate(reminder.dueDateTime);
  const slotText = formatReadableDate(slot.fireAt);
  const slotLabel = String(slot.label ?? 'Reminder Alert').trim();
  const location = String(reminder.location ?? '').trim();
  const refNo = String(reminder.referenceNo ?? '').trim();
  const clientName = String(reminder.clientName ?? '').trim();

  const subject = `[Meridian Reminder] ${title} — ${slotLabel}`;

  const textLines = [
    `Hello ${recipientName || 'Team Member'},`,
    '',
    `You have a scheduled reminder from Meridian Constructions Reminder App:`,
    '',
    `Reminder: ${title}`,
    `Alert Slot: ${slotLabel} (${slotText} IST)`,
    `Due Date & Time: ${dueText} IST`,
    `Category: ${category}`,
  ];
  if (location) textLines.push(`Location: ${location}`);
  if (refNo) textLines.push(`Tender ID: ${refNo}`);
  if (clientName) textLines.push(`Client: ${clientName}`);
  textLines.push('', 'Open app: https://reminder-app-m9rt.onrender.com/');

  const extraRows = [
    location
      ? `<tr><td style="padding:6px 0;color:#64748b;font-size:13px;">Location</td><td style="padding:6px 0;color:#172542;font-weight:600;font-size:13px;">${escapeHtml(location)}</td></tr>`
      : '',
    refNo
      ? `<tr><td style="padding:6px 0;color:#64748b;font-size:13px;">Tender ID</td><td style="padding:6px 0;color:#172542;font-weight:600;font-size:13px;">${escapeHtml(refNo)}</td></tr>`
      : '',
    clientName
      ? `<tr><td style="padding:6px 0;color:#64748b;font-size:13px;">Client</td><td style="padding:6px 0;color:#172542;font-weight:600;font-size:13px;">${escapeHtml(clientName)}</td></tr>`
      : '',
  ].join('');

  const html = `<!DOCTYPE html>
<html>
<body style="margin:0;padding:20px;background:#F6F5F0;font-family:'Segoe UI',Arial,sans-serif;color:#172542;">
  <div style="max-width:560px;margin:0 auto;background:#FFFFFF;border:1px solid #DCE3EE;border-radius:14px;overflow:hidden;">
    <div style="background:linear-gradient(135deg,#172542,#253B66);padding:20px 24px;color:#FFFFFF;">
      <div style="font-size:11px;letter-spacing:1.2px;font-weight:700;color:#DDA852;">MERIDIAN CONSTRUCTIONS · REMINDER ALERT</div>
      <h2 style="margin:6px 0 0;font-size:19px;font-weight:700;">${escapeHtml(title)}</h2>
    </div>
    <div style="padding:20px 24px;">
      <p style="margin:0 0 14px;font-size:14px;color:#334155;">Hello <strong>${escapeHtml(recipientName || 'Team Member')}</strong>,</p>
      <table style="width:100%;border-collapse:collapse;">
        <tr><td style="padding:6px 0;color:#64748b;font-size:13px;width:130px;">Alert Window</td><td style="padding:6px 0;color:#C28E3B;font-weight:700;font-size:13px;">${escapeHtml(slotLabel)} (${escapeHtml(slotText)} IST)</td></tr>
        <tr><td style="padding:6px 0;color:#64748b;font-size:13px;">Due Date</td><td style="padding:6px 0;color:#172542;font-weight:700;font-size:13px;">${escapeHtml(dueText)} IST</td></tr>
        <tr><td style="padding:6px 0;color:#64748b;font-size:13px;">Category</td><td style="padding:6px 0;color:#172542;font-weight:600;font-size:13px;">${escapeHtml(category)}</td></tr>
        ${extraRows}
      </table>
      <div style="margin-top:20px;">
        <a href="https://reminder-app-m9rt.onrender.com/" style="display:inline-block;background:#172542;color:#FFFFFF;text-decoration:none;padding:10px 18px;border-radius:8px;font-size:13px;font-weight:700;">Open Meridian Reminder</a>
      </div>
    </div>
  </div>
</body>
</html>`;

  return { subject, text: textLines.join('\n'), html };
}

export async function sendMailViaEnv(
  { to, subject, text, html },
  env = process.env,
) {
  const brevoKey = String(env.BREVO_API_KEY ?? '').trim();
  const fromEmail = String(
    env.SMTP_FROM ?? env.SMTP_USER ?? 'reminders@meridian-constructions.local',
  ).trim();
  const fromName = String(
    env.SMTP_FROM_NAME ?? 'Meridian Reminder',
  ).trim();

  if (brevoKey.length > 0) {
    const res = await fetch('https://api.brevo.com/v3/smtp/email', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'api-key': brevoKey,
      },
      body: JSON.stringify({
        sender: { name: fromName, email: fromEmail },
        to: [{ email: to }],
        subject,
        htmlContent: html,
        textContent: text,
      }),
    });
    if (!res.ok) {
      const body = await res.text();
      return { ok: false, error: `Brevo error (${res.status}): ${body}` };
    }
    const data = await res.json();
    return { ok: true, messageId: String(data?.messageId ?? 'brevo-ok') };
  }

  const smtpUser = String(env.SMTP_USER ?? '').trim();
  const smtpPass = String(env.SMTP_PASS ?? '').trim();
  if (!smtpUser || !smtpPass) {
    return { ok: false, error: 'Email not configured (missing SMTP_USER / SMTP_PASS or BREVO_API_KEY).' };
  }

  const smtpHost =
    String(env.SMTP_HOST ?? '').trim() ||
    (smtpUser.toLowerCase().endsWith('@gmail.com')
      ? 'smtp.gmail.com'
      : 'smtp.gmail.com');
  const smtpPort = Number(env.SMTP_PORT ?? 465);
  const secure = smtpPort === 465;

  const transporter = nodemailer.createTransport({
    host: smtpHost,
    port: smtpPort,
    secure,
    auth: {
      user: smtpUser,
      pass: smtpPass,
    },
  });

  const info = await transporter.sendMail({
    from: `"${fromName}" <${fromEmail}>`,
    to,
    subject,
    text,
    html,
  });

  return { ok: true, messageId: String(info?.messageId ?? 'smtp-ok') };
}
