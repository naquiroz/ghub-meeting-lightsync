importScripts("build-config.js");

chrome.runtime.onConnect.addListener(page => {
  if (page.name !== "meeting" || !page.sender?.url) {
    page.disconnect();
    return;
  }
  const {hostname, protocol, pathname} = new URL(page.sender.url);
  let source;
  if (hostname === "meet.google.com" && /^\/[a-z]{3}-[a-z]{4}-[a-z]{3}(\/|$)/i.test(pathname)) {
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

  const socket = new WebSocket("ws://127.0.0.1:43187/call", BRIDGE_PROTOCOL);
  let heartbeat;
  let ended = false;
  const send = () => {
    if (socket.readyState === WebSocket.OPEN) socket.send(source);
  };
  page.onDisconnect.addListener(() => {
    ended = true;
    clearInterval(heartbeat);
    socket.close();
  });
  socket.onopen = () => {
    send();
    heartbeat = setInterval(send, 15000);
  };
  socket.onerror = () => {
    if (!ended) page.postMessage({problem: "No se pudo conectar con la app local."});
  };
  socket.onclose = () => {
    clearInterval(heartbeat);
    if (!ended) page.disconnect();
  };
});
