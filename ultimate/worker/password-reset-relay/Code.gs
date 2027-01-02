/**
 * RAHI ELITE — owner-only password reset mail relay.
 * Deploy as a Google Apps Script Web App, executing as the deploying owner.
 * Before deployment, set Script Property RELAY_SECRET to a random 32+ character secret.
 */
const OWNER_EMAIL = "rahielitett@gmail.com";

function doPost(e) {
  try {
    const body = JSON.parse((e && e.postData && e.postData.contents) || "{}");
    const expected = PropertiesService.getScriptProperties().getProperty("RELAY_SECRET");
    if (!expected || typeof body.secret !== "string" || !constantTimeEqual_(body.secret, expected)) {
      Logger.log("relay rejected: unauthorized (missing or mismatched secret)");
      return output_({ ok: false, error: "unauthorized" });
    }
    if (body.action !== "send_owner_reset_code" ||
        String(body.to || "").toLowerCase() !== OWNER_EMAIL ||
        !/^\d{6}$/.test(String(body.code || ""))) {
      Logger.log("relay rejected: invalid_request");
      return output_({ ok: false, error: "invalid_request" });
    }

    const lock = LockService.getScriptLock();
    if (!lock.tryLock(5000)) { Logger.log("relay rejected: lock busy"); return output_({ ok: false, error: "busy" }); }
    try {
      const props = PropertiesService.getScriptProperties();
      const now = Date.now();
      const last = Number(props.getProperty("LAST_SENT_AT") || "0");
      if (now - last < 60000) { Logger.log("relay rejected: rate_limited"); return output_({ ok: false, error: "rate_limited" }); }
      if (MailApp.getRemainingDailyQuota() < 1) { Logger.log("relay rejected: quota_exhausted"); return output_({ ok: false, error: "quota_exhausted" }); }
      MailApp.sendEmail({
        to: OWNER_EMAIL,
        subject: "RAHI ELITE — Password reset verification code",
        body: "Your RAHI ELITE Staging password reset code is: " + body.code +
          "\n\nThis code expires in 10 minutes. If you did not request it, ignore this email. " +
          "Never share this code with anyone.\n\nThis email is for the Staging system only."
      });
      props.setProperty("LAST_SENT_AT", String(now));
    } finally {
      lock.releaseLock();
    }
    return output_({ ok: true });
  } catch (err) {
    // Log only the exception message; never log request data, secrets, or verification codes.
    Logger.log("relay send_failed: " + String(err && err.message ? err.message : err));
    return output_({ ok: false, error: "send_failed" });
  }
}

function doGet() {
  return output_({ service: "RAHI ELITE owner mail relay", status: "ready" });
}

function output_(value) {
  return ContentService.createTextOutput(JSON.stringify(value))
    .setMimeType(ContentService.MimeType.JSON);
}

function constantTimeEqual_(a, b) {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}

/**
 * Run once from the Apps Script editor to set a new random relay secret.
 * Copy the generated value directly into Cloudflare as RELAY_SECRET.
 * Never paste it into ChatGPT or commit it to GitHub.
 */
function initializeRelaySecret() {
  const secret = Utilities.getUuid() + Utilities.getUuid() + Utilities.getUuid();
  PropertiesService.getScriptProperties().setProperty("RELAY_SECRET", secret);
  Logger.log("Relay secret initialized. Copy it from the execution log into Cloudflare secret RELAY_SECRET. Do not share it.");
}
