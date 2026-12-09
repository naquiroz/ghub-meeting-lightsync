import Image from "next/image";
import Link from "next/link";

const repository = "https://github.com/naquiroz/ghub-meeting-lightsync";

export default function Home() {
  return (
    <div className="shell">
      <header className="site-header">
        <a className="brand" href="/">
          <Image src="/app-icon.png" alt="" width={36} height={36} />
          <span>G HUB Meetings</span>
        </a>
        <a className="text-link" href={repository}>GitHub <span aria-hidden="true">↗</span></a>
      </header>
      <main>
        <section className="hero" aria-labelledby="site-title">
          <div className="hero-copy">
            <p className="platform">A tiny app for macOS</p>
            <h1 id="site-title">The right profile.<br /><em>Right on cue.</em></h1>
            <p className="intro">
              G HUB Meetings switches to your Logitech meeting profile when you join a call
              and restores your previous profile when you leave.
            </p>
            <div className="cta-group">
              <a className="primary-link" href={`${repository}#build-and-install`}>Build for Mac <span aria-hidden="true">↗</span></a>
              <span className="requirement">macOS 14 or later</span>
            </div>
          </div>
          <figure className="preview">
            <div className="window">
              <div className="window-bar" aria-hidden="true">
                <span className="traffic"><i /><i /><i /></span>
                <span>G HUB Meetings</span>
              </div>
              <Image
                src="/control-window.png"
                alt="G HUB Meetings control window with the Meetings profile active in Google Meet"
                width={820}
                height={628}
                sizes="(max-width: 710px) 85vw, 440px"
                loading="eager"
              />
            </div>
          </figure>
        </section>

        <section className="details" aria-label="How G HUB Meetings works">
          <div>
            <h2>Meet, Chat, Zoom, and Teams</h2>
            <p>Supports Google Chat huddles in the Safari web app or in Chromium, plus Meet, Zoom, and Teams calls.</p>
          </div>
          <div>
            <h2>Works while you’re muted</h2>
            <p>It detects the call itself, so you can mute your mic or switch apps mid-meeting.</p>
          </div>
          <div>
            <h2>Back to your usual setup</h2>
            <p>When the last call ends, the app restores your profile and automatic switching setting.</p>
          </div>
        </section>
      </main>
      <footer>
        <span>An independent Mac utility.</span>
        <div>
          <Link href="/privacy">Privacy</Link>
          <a href={`${repository}/issues`}>Support</a>
        </div>
      </footer>
    </div>
  );
}
