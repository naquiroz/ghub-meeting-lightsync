const provider = location.hostname === "meet.google.com" ? "meet"
  : /(^|\.)zoom(gov)?\.us$|(^|\.)zoomgov\.com$/.test(location.hostname) ? "zoom"
  : "teams";

const hangupLabels = {
  meet: /^(leave (call|meeting)|salir de la (llamada|reunión)|abandonar la (llamada|reunión)|colgar)$/i,
  zoom: /^(leave|leave meeting|end|end meeting|end meeting for all|salir|salir de la reunión|abandonar la reunión|finalizar|finalizar (la )?reunión)$/i
};

function available(control) {
  return control && !control.closest('[hidden], [inert], [aria-hidden="true"]')
    && control.getClientRects().length > 0
    && getComputedStyle(control).visibility === "visible";
}

function inCall() {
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
    const connection = chrome.runtime.connect({name: "meeting"});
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
  attributeFilter: ["aria-label", "aria-hidden", "hidden", "data-tid"]
});
setInterval(scheduleScan, 1500);
addEventListener("pageshow", scheduleScan);
addEventListener("pagehide", () => {
  port?.disconnect();
  port = undefined;
});
scheduleScan();
