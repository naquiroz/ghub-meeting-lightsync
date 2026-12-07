import "./site.css";

export const metadata = {
  title: "G HUB Meetings for Mac",
  description: "Switch to your Logitech G HUB Meetings profile automatically when you join a call."
};

export default function RootLayout({ children }) {
  return (
    <html lang="en">
      <body>{children}</body>
    </html>
  );
}
