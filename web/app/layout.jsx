import './styles.css';

export const metadata = {
  title: 'A drive shared from Went This Way',
  description: 'A private drive shared with you.',
  robots: { index: false, follow: false },
};

export default function Layout({ children }) {
  return <html lang="en"><body>{children}</body></html>;
}
