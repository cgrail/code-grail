import { readFileSync } from 'node:fs';

const repository = 'https://github.com/cgrail/code-grail';

/** The start of the README file of the project, so that the first page does not repeat its text. */
const readme = () => readFileSync(new URL('../README.md', import.meta.url), 'utf8').split('\n## Documentation')[0];

/** @type {import('@docusaurus/types').Config} */
export default {
  title: 'Code Grail',
  tagline: 'Each project and each worktree gets its own VS Code in its own Linux container',
  url: 'https://grails.de',
  // GitHub Pages serves the repository at its name.
  baseUrl: '/code-grail/',
  trailingSlash: true,
  onBrokenLinks: 'throw',
  onBrokenAnchors: 'throw',
  markdown: {
    // Plain Markdown: the text has names like <project>, which MDX reads as a tag.
    format: 'md',
    hooks: { onBrokenMarkdownLinks: 'throw' },
    preprocessor: ({ fileContent }) => fileContent.replace('<!-- README -->', readme),
  },
  presets: [
    ['classic', {
      docs: { path: 'content', routeBasePath: '/', editUrl: `${repository}/edit/main/docs/` },
      blog: false,
      pages: false,
    }],
  ],
  themeConfig: {
    colorMode: { respectPrefersColorScheme: true },
    navbar: {
      title: 'Code Grail',
      items: [
        { to: '/start', label: 'Get started', position: 'left' },
        { to: '/help', label: 'Help', position: 'left' },
        { href: `${repository}/releases/latest/download/CodeGrail.dmg`, label: 'Download', position: 'right' },
        { href: repository, label: 'GitHub', position: 'right' },
      ],
    },
  },
};
