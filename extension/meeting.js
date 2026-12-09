const fromChat = location.hostname === "chat.google.com"
  || (location.hostname === "meet.google.com" && window.top !== window
    && (location.ancestorOrigins?.contains("https://chat.google.com")
      || /^https:\/\/chat\.google\.com(?:\/|$)/.test(document.referrer)));
const provider = fromChat ? "chat"
  : location.hostname === "meet.google.com" ? "meet"
  : /(^|\.)zoom\.us$|(^|\.)zoomgov\.com$/.test(location.hostname) ? "zoom"
  : "teams";

const hangupLabels = {
  meet: /^(leave (call|meeting)|salir de la (llamada|reunión)|abandonar la (llamada|reunión)|colgar)$/i,
  zoom: /^(leave|leave meeting|end|end meeting|end meeting for all|salir|salir de la reunión|abandonar la reunión|finalizar|finalizar (la )?reunión)$/i
};

function available(control) {
  return control && !control.closest('[hidden], [inert], [aria-hidden="true"]')
    && control.getClientRects().length > 0
    && control.ownerDocument.defaultView.getComputedStyle(control).visibility === "visible";
}

const explicitHuddleEnd = /^(?:leave|end) (?:the )?huddle$|^(?:salir del|abandonar el|finalizar el) huddle$/i;
const callEnd = /^(?:end (?:the )?call|leave (?:the )?call|hang up|finalizar (?:la )?llamada|salir de la llamada|abandonar la llamada|colgar)$/i;
const huddleControl = /^(?:open meet in (?:a )?(?:new )?tab|abrir meet en una pestaña(?: nueva)?|(?:mute|unmute)(?: (?:mic|microphone))?|microphone|micrófono|turn (?:off|on) (?:microphone|camera)|(?:silenciar|activar|desactivar) (?:el )?micrófono|(?:activar|desactivar) (?:la )?cámara)$/i;

function hasChatCallControls(root) {
  let hasEnd = false;
  let hasControl = false;
  for (const button of root.querySelectorAll('button, [role="button"]')) {
    if (button.disabled || button.getAttribute("aria-disabled") === "true") continue;
    const labels = ["aria-label", "title", "data-tooltip"].map(attribute =>
      button.getAttribute(attribute)?.replace(/\s*\([^)]*\)\s*$/, "").trim() ?? ""
    );
    const explicitEnd = labels.some(label => explicitHuddleEnd.test(label));
    const end = labels.some(label => callEnd.test(label));
    const control = labels.some(label => huddleControl.test(label));
    if (!(explicitEnd || end || control) || !available(button)) continue;
    if (explicitEnd) return true;
    hasEnd ||= end;
    hasControl ||= control;
    if (hasEnd && hasControl) return true;
  }
  return false;
}

function inCall() {
  if (provider === "chat") {
    if (hasChatCallControls(document)) return true;
    const floatingDocument = window.documentPictureInPicture?.window?.document;
    return Boolean(floatingDocument && hasChatCallControls(floatingDocument));
  }
  if (provider === "meet" && !/^\/[a-z]{3}-[a-z]{4}-[a-z]{3}(\/|$)/i.test(location.pathname)) {
    return false;
  }
  if (provider === "teams") {
    const markers = '#hangup-button, [data-tid="hangup-button"], #call-duration-custom, [data-tid="call-duration-custom"]';
    return Boolean(document.querySelector(markers));
  }
  if (provider === "zoom") {
    const markers = '.footer__leave-btn, .footer-button__leave-btn, #wc-footer-left .leave-meeting-options__btn';
    if (document.querySelector(markers)) return true;
    if (!document.querySelector('#wc-footer, .meeting-app, .meeting-client')) return false;
  }
  for (const button of document.querySelectorAll('button, [role="button"]')) {
    if (!available(button)) continue;
    const labels = [button.getAttribute("aria-label"), button.getAttribute("title"),
      button.getAttribute("data-tooltip"), button.textContent?.trim()];
    if (labels.some(label => label && hangupLabels[provider].test(
      label.trim().replace(/\s*\([^)]*\)\s*$/, "")
    ))) return true;
    if (provider === "meet" && button.querySelector("i, .material-icons, .google-symbols")?.textContent?.trim() === "call_end") {
      return true;
    }
  }
  return false;
}

let port;
let scanTimer;
let nextConnection = 0;
let lastProblem;

function scan() {
  scanTimer = undefined;
  if (!inCall()) {
    port?.disconnect();
    port = undefined;
    return;
  }
  if (port || Date.now() < nextConnection) return;
  try {
    const connection = chrome.runtime.connect({name: provider === "chat" ? "chat-huddle" : "meeting"});
    port = connection;
    connection.onMessage.addListener(({problem}) => {
      if (problem && problem !== lastProblem) console.warn("G HUB Meetings:", problem);
      lastProblem = problem;
    });
    connection.onDisconnect.addListener(() => {
      void chrome.runtime.lastError;
      if (port === connection) port = undefined;
      nextConnection = Date.now() + 3000;
    });
  } catch {
    nextConnection = Date.now() + 3000;
  }
}

const scheduleScan = () => {
  if (!scanTimer) scanTimer = setTimeout(scan, 250);
};
new MutationObserver(scheduleScan).observe(document.documentElement, {
  subtree: true, childList: true, attributes: true,
  attributeFilter: ["aria-label", "aria-hidden", "aria-disabled", "disabled", "hidden", "data-tid"]
});
setInterval(scheduleScan, 1500);
addEventListener("pageshow", scheduleScan);
addEventListener("pagehide", () => {
  port?.disconnect();
  port = undefined;
});
scheduleScan();
