import { defineConfig } from 'vitepress'

const repo = 'https://github.com/JosunLP/myDex'

// The handbook is served from GitHub Pages under /myDex/. Every link,
// asset and the search index use this base, so nested pages also work when
// opened directly or reloaded.
export default defineConfig({
  base: '/myDex/',
  lang: 'en',
  title: 'myDex Handbook',
  titleTemplate: ':title · myDex',
  description:
    'Your offline Pokédex for every game – how to use it, sync your own devices and contribute.',
  cleanUrls: true,
  lastUpdated: true,
  // A broken internal link fails the build (and with it the PR check).
  ignoreDeadLinks: false,
  // Only the handbook pages are published – no app packages, configs or backups.
  srcExclude: ['README.md'],
  head: [
    ['link', { rel: 'icon', type: 'image/png', href: '/myDex/mark.png' }],
    ['meta', { name: 'theme-color', content: '#cf3634' }],
    ['meta', { property: 'og:title', content: 'myDex Handbook' }],
    ['meta', { property: 'og:image', content: '/myDex/app-icon.png' }],
  ],
  themeConfig: {
    logo: { src: '/mark.png', alt: '' },
    siteTitle: 'myDex',
    search: { provider: 'local' },
    nav: [
      { text: 'Use', link: '/use/', activeMatch: '^/(use|install)/' },
      { text: 'Self-host sync', link: '/self-host/', activeMatch: '^/self-host/' },
      { text: 'Contribute', link: '/develop/', activeMatch: '^/develop/' },
      { text: 'Status', link: '/status' },
    ],
    sidebar: {
      '/use/': useSidebar(),
      '/install/': useSidebar(),
      '/self-host/': [
        {
          text: 'Self-host sync',
          items: [
            { text: 'Sync two devices', link: '/self-host/' },
            { text: 'Run the server', link: '/self-host/server' },
            { text: 'Connect devices', link: '/self-host/devices' },
            { text: 'Conflict copies', link: '/self-host/conflicts' },
            { text: 'Troubleshooting', link: '/self-host/troubleshooting' },
            { text: 'Catalog updates', link: '/self-host/catalog-updates' },
          ],
        },
      ],
      '/develop/': [
        {
          text: 'Contribute',
          items: [
            { text: 'First green test', link: '/develop/' },
            { text: 'Monorepo map', link: '/develop/monorepo' },
            { text: 'Data pipeline', link: '/develop/data-pipeline' },
            { text: 'Tests and checks', link: '/develop/testing' },
            { text: 'Packages and releases', link: '/develop/release' },
            { text: 'Architecture decisions', link: '/develop/decisions' },
          ],
        },
      ],
    },
    socialLinks: [{ icon: 'github', link: repo }],
    editLink: {
      pattern: `${repo}/edit/main/website/:path`,
      text: 'Suggest a change to this page',
    },
    footer: {
      message:
        'Unofficial fan project – not affiliated with Nintendo, Game Freak or The Pokémon Company. <a href="/myDex/legal">Rights and notices</a>',
      copyright: 'Code under the MIT License; data, images and fonts keep their own licences – see Rights and notices.',
    },
    outline: { level: [2, 3] },
  },
})

function useSidebar() {
  return [
    {
      text: 'Use myDex',
      items: [
        { text: 'Getting started', link: '/use/' },
        { text: 'International and regional Dex', link: '/use/pokedex' },
        { text: 'The Pokémon page', link: '/use/pokemon-page' },
        { text: 'Search, filter and sort', link: '/use/search' },
        { text: 'Reference and comparison', link: '/use/reference' },
        { text: 'Collection and teams', link: '/use/collection-teams' },
      ],
    },
    {
      text: 'Data',
      items: [
        { text: 'Data gaps', link: '/use/data-gaps' },
        { text: 'Coverage per game', link: '/use/coverage' },
        { text: 'Backup and restore', link: '/use/backup' },
      ],
    },
    {
      text: 'More',
      items: [
        { text: 'Stream overlay', link: '/use/overlay' },
        { text: 'Keyboard and accessibility', link: '/use/accessibility' },
        { text: 'Questions and problems', link: '/use/faq' },
      ],
    },
    {
      text: 'Install',
      items: [
        { text: 'Overview', link: '/install/' },
        { text: 'Windows', link: '/install/windows' },
        { text: 'macOS', link: '/install/macos' },
        { text: 'Linux', link: '/install/linux' },
        { text: 'Android', link: '/install/android' },
      ],
    },
  ]
}
