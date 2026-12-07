const form = document.querySelector("form");
const code = document.querySelector("#code");
const status = document.querySelector("#status");
const submit = form.querySelector("button");

chrome.storage.local.get("pairingCode").then(({pairingCode}) => {
  status.textContent = pairingCode || BRIDGE_PROTOCOL
    ? "Pairing is set up. You can reconnect with a new code."
    : "Open the Mac app, copy its pairing code, then paste it here.";
});

function checkConnection(pairingCode) {
  return new Promise((resolve, reject) => {
    const socket = new WebSocket("ws://127.0.0.1:43187/call", `ghub-meetings-${pairingCode}`);
    const timer = setTimeout(() => {
      socket.close();
      reject();
    }, 2500);
    socket.onopen = () => {
      clearTimeout(timer);
      socket.close();
      resolve();
    };
    socket.onclose = () => {
      clearTimeout(timer);
      reject();
    };
  });
}

form.addEventListener("submit", async event => {
  event.preventDefault();
  const pairingCode = code.value.trim().toLowerCase();
  if (!/^[a-f0-9]{48}$/.test(pairingCode)) {
    status.textContent = "Paste the full code from G HUB Meetings.";
    return;
  }
  submit.disabled = true;
  status.textContent = "Connecting…";
  try {
    await checkConnection(pairingCode);
    await chrome.storage.local.set({pairingCode});
    code.value = "";
    status.textContent = "Connected to G HUB Meetings.";
  } catch {
    status.textContent = "Check that G HUB Meetings is open and copy a fresh code.";
  } finally {
    submit.disabled = false;
  }
});
