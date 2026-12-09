importScripts("build-config.js");

chrome.storage.local.setAccessLevel({accessLevel: "TRUSTED_CONTEXTS"});

chrome.runtime.onConnect.addListener(async page => {
  if (!["meeting", "chat-huddle"].includes(page.name) || !page.sender?.url) {
    page.disconnect();
    return;
  }
  const {hostname, protocol, pathname} = new URL(page.sender.url);
  let source;
  if (page.name === "chat-huddle") {
    if (hostname === "chat.google.com" || (hostname === "meet.google.com" && page.sender.frameId > 0)) {
      source = "chat";
    }
  } else if (hostname === "meet.google.com" && /^\/[a-z]{3}-[a-z]{4}-[a-z]{3}(\/|$)/i.test(pathname)) {
    source = "meet";
  } else if (/(^|\.)zoom\.us$|(^|\.)zoomgov\.com$/.test(hostname) && pathname.startsWith("/wc/")) {
    source = "zoom";
  } else if (/(^|\.)teams\.microsoft\.com$|^teams\.(live\.com|cloud\.microsoft)$/.test(hostname)) {
    source = "teams";
  }
  if (protocol !== "https:" || !source) {
    page.disconnect();
    return;
  }

  let socket;
  let heartbeat;
  let ended = false;
  page.onDisconnect.addListener(() => {
    ended = true;
    clearInterval(heartbeat);
    socket?.close();
  });
  const { pairingCode } = await chrome.storage.local.get("pairingCode");
  if (ended) return;
  const bridgeProtocol = /^[a-f0-9]{48}$/.test(pairingCode ?? "")
    ? `ghub-meetings-${pairingCode}`
    : BRIDGE_PROTOCOL;
  if (!bridgeProtocol) {
    page.postMessage({problem: "Pair the extension with the Mac app first."});
    page.disconnect();
    return;
  }

  socket = new WebSocket("ws://127.0.0.1:43187/call", bridgeProtocol);
  const send = () => {
    if (socket.readyState === WebSocket.OPEN) socket.send(source);
  };
  socket.onopen = () => {
    send();
    heartbeat = setInterval(send, 15000);
  };
  socket.onerror = () => {
    if (!ended) page.postMessage({problem: "Could not connect to the Mac app."});
  };
  socket.onclose = () => {
    clearInterval(heartbeat);
    if (!ended) page.disconnect();
  };
});
