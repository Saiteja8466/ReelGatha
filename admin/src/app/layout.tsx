import type { Metadata } from 'next';
import './globals.css';

export const metadata: Metadata = {
  title: 'ReelGatha Studio & Admin Console',
  description:
    'Manage short dramas, seasons, episodes, video uploads, memberships, Razorpay payments, wallets and analytics for ReelGatha.',
};

export default function RootLayout({
  children,
}: Readonly<{
  children: React.ReactNode;
}>) {
  return (
    <html lang="en" className="dark">
      <body className="min-h-screen bg-obsidian text-zinc-100 antialiased">{children}</body>
    </html>
  );
}
