import Link from "next/link";

export const metadata = { title: "Privacy | G HUB Meetings" };

export default function Privacy() {
  return (
    <main className="policy">
      <Link className="text-link" href="/">← G HUB Meetings</Link>
      <h1>Privacy</h1>
      <p>G HUB Meetings and its Chrome extension process call status locally on your Mac.</p>
      <h2>Meeting pages</h2>
      <p>
        The extension checks the call controls on Google Meet, Google Chat, Zoom, and Microsoft Teams
        to see whether you have joined a call. It sends the service name and connection
        status to the Mac app over a loopback connection on the same device.
      </p>
      <h2>Local storage</h2>
      <p>
        The extension keeps the pairing code in Chrome’s local extension storage. The Mac
        app keeps the previous G HUB profile and switching setting locally long enough to
        restore them after a call or interruption. The app uses macOS Accessibility when
        enabled to detect supported desktop meetings.
      </p>
      <h2>Data collection</h2>
      <p>
        The app and extension do not collect audio, video, meeting content, or browsing
        history. They send no meeting or pairing data to a remote server.
      </p>
      <p><a href="https://github.com/naquiroz/ghub-meeting-lightsync/issues">Contact the project about privacy</a></p>
    </main>
  );
}
