<script setup lang="ts">
import { withBase } from 'vitepress'
import coverage from '../../data/coverage.json'
import AppMock from './AppMock.vue'
import Cards from './Cards.vue'
import TypeCalculator from './TypeCalculator.vue'

const format = (n: number) => n.toLocaleString('en')
const numbers = [
  [format(coverage.totals.species), 'Pokémon species'],
  [format(coverage.totals.games), 'game versions'],
  [format(coverage.totals.learnsets), 'learnset entries'],
  [format(coverage.totals.encounters), 'encounters'],
]
const features = [
  { icon: 'dex', title: 'Every game, exactly', text: 'Types, stats, moves and locations follow the game you play.', link: '/use/pokedex' },
  { icon: 'page', title: 'The Pokémon page', text: 'Info, moves, gallery and your teams in four tabs.', link: '/use/pokemon-page' },
  { icon: 'filter', title: 'Search, filter, sort', text: 'Eleven languages, favourites, presets and nine sort orders.', link: '/use/search' },
  { icon: 'book', title: 'Reference', text: 'Items, moves, abilities, natures, type calculator, comparison.', link: '/use/reference' },
  { icon: 'heart', title: 'Collection and teams', text: 'Per game and across games, with a team check that stays honest.', link: '/use/collection-teams' },
  { icon: 'shield', title: 'Private by design', text: 'No account, no tracking. The standard Android app cannot even go online.', link: '/use/backup' },
]

// Opens the built-in local search (same as pressing "/" or Ctrl+K).
function openSearch() {
  const button = document.querySelector<HTMLButtonElement>('.VPNavBarSearch button')
  button?.click()
}

const entries = [
  {
    key: 'use',
    title: 'Use myDex',
    question: 'How do I find the right data for my game?',
    result: 'You know which Pokédex you are looking at and what a data gap means.',
    link: '/use/',
    status: 'offline',
    statusText: 'Works offline',
  },
  {
    key: 'host',
    title: 'Self-host sync',
    question: 'How do I keep two devices in sync?',
    result: 'A catch on your phone shows up on your computer.',
    link: '/self-host/',
    status: 'optional',
    statusText: 'Optional',
  },
  {
    key: 'dev',
    title: 'Contribute',
    question: 'How do I get from cloning to the first green test?',
    result: 'The domain tests pass on your machine.',
    link: '/develop/',
    status: 'optional',
    statusText: 'For developers',
  },
]
</script>

<template>
  <main class="home">
    <section class="casing" aria-labelledby="home-title">
      <div class="top">
        <svg class="lens" viewBox="0 0 120 120" aria-hidden="true">
          <defs>
            <radialGradient id="lensGlow" cx="38%" cy="34%" r="70%">
              <stop offset="0" stop-color="#cfeaff" />
              <stop offset="0.35" stop-color="#9fd2fa" />
              <stop offset="1" stop-color="#2f74b5" />
            </radialGradient>
          </defs>
          <circle cx="60" cy="60" r="56" fill="#f3f0ee" />
          <circle cx="60" cy="60" r="47" fill="#1d1a1b" opacity="0.15" />
          <circle cx="60" cy="60" r="44" fill="url(#lensGlow)" />
          <ellipse cx="44" cy="40" rx="14" ry="9" fill="#fff" opacity="0.75" transform="rotate(-30 44 40)" />
        </svg>
        <ul class="leds" aria-hidden="true">
          <li class="led red" />
          <li class="led yellow" />
          <li class="led green" />
        </ul>
      </div>

      <div class="display">
        <p class="eyebrow">Field handbook</p>
        <h1 id="home-title">myDex</h1>
        <p class="lead">
          Your offline Pokédex for every game. This handbook shows what the app can do, how to
          sync your own devices and how to contribute.
        </p>
        <button class="search" type="button" @click="openSearch">
          <svg viewBox="0 0 24 24" width="20" height="20" aria-hidden="true">
            <path
              fill="currentColor"
              d="M15.5 14h-.79l-.28-.27a6.5 6.5 0 1 0-.7.7l.27.28v.79l5 4.99L20.49 19zm-6 0a4.5 4.5 0 1 1 0-9 4.5 4.5 0 0 1 0 9"
            />
          </svg>
          <span>Search the handbook</span>
          <kbd>/</kbd>
        </button>
        <p class="note">
          myDex is a private fan project; there is no public download.
          <a :href="withBase('/legal')">Rights and notices</a>
        </p>
      </div>
    </section>

    <dl class="numbers" aria-label="What the catalog contains">
      <div v-for="[value, label] in numbers" :key="label">
        <dt>{{ label }}</dt>
        <dd>{{ value }}</dd>
      </div>
    </dl>

    <nav class="entries" aria-label="Where to start">
      <a v-for="e in entries" :key="e.key" class="entry" :href="withBase(e.link)">
        <span class="status" :class="e.status"><span class="dot" aria-hidden="true" />{{ e.statusText }}</span>
        <h2>{{ e.title }}</h2>
        <p class="question">{{ e.question }}</p>
        <p class="result"><strong>You will end with:</strong> {{ e.result }}</p>
        <span class="go" aria-hidden="true">Start →</span>
      </a>
    </nav>

    <section class="split" aria-labelledby="tour">
      <div>
        <h2 id="tour" class="title">One page per Pokémon, in its colour</h2>
        <p class="sub">
          Everything about a Pokémon sits behind four tabs. Tap through the sketch, then read the
          <a :href="withBase('/use/pokemon-page')">tour of the Pokémon page</a>.
        </p>
        <Cards :items="features" />
      </div>
      <AppMock />
    </section>

    <section aria-labelledby="try">
      <h2 id="try" class="title">Try the type calculator</h2>
      <p class="sub">The same charts as in the app, including the rules of the older games.</p>
      <TypeCalculator />
    </section>
  </main>
</template>

<style scoped>
.home {
  max-width: 1080px;
  margin: 0 auto;
  padding: 32px 24px 64px;
}

.casing {
  position: relative;
  display: grid;
  grid-template-columns: 1fr;
  gap: 20px;
  padding: 24px 24px 28px;
  border-radius: 28px 28px 28px 28px;
  background: linear-gradient(160deg, var(--dex-red) 0%, var(--dex-red-dark) 100%);
  box-shadow: 0 18px 40px -18px rgba(158, 36, 38, 0.55);
}
.top {
  display: flex;
  align-items: flex-start;
  gap: 16px;
}
.lens {
  width: 88px;
  height: 88px;
  flex: none;
  filter: drop-shadow(0 4px 8px rgba(0, 0, 0, 0.25));
}
.leds {
  display: flex;
  gap: 10px;
  margin: 8px 0 0;
  padding: 0;
  list-style: none;
}
.led {
  width: 16px;
  height: 16px;
  border-radius: 50%;
  border: 3px solid var(--dex-rim);
}
.led.red { background: var(--dex-led-red); }
.led.yellow { background: var(--dex-led-yellow); }
.led.green { background: var(--dex-led-green); animation: blink 3.2s ease-in-out infinite; }
@keyframes blink {
  0%, 80%, 100% { opacity: 1; }
  90% { opacity: 0.35; }
}

/* The calm "screen" inside the casing. */
.display {
  padding: 28px 28px 24px;
  border-radius: 18px;
  background: var(--vp-c-bg);
  border: 6px solid var(--dex-hinge);
}
.eyebrow {
  margin: 0;
  font-family: var(--vp-font-family-mono);
  font-weight: 700;
  font-size: 13px;
  letter-spacing: 0.08em;
  text-transform: uppercase;
  color: var(--vp-c-brand-1);
}
h1 {
  margin: 4px 0 8px;
  font-size: clamp(40px, 7vw, 64px);
  line-height: 1.05;
  font-weight: 800;
  letter-spacing: -0.03em;
}
.lead {
  max-width: 46ch;
  margin: 0 0 20px;
  font-size: 18px;
  line-height: 1.55;
  color: var(--vp-c-text-2);
}
.search {
  display: flex;
  align-items: center;
  gap: 12px;
  width: 100%;
  max-width: 520px;
  min-height: 48px;
  padding: 0 16px;
  border-radius: 14px;
  border: 1px solid var(--vp-c-divider);
  background: var(--vp-c-bg-soft);
  color: var(--vp-c-text-2);
  font-size: 16px;
  cursor: pointer;
  transition: border-color 0.2s;
}
.search:hover { border-color: var(--vp-c-brand-2); }
.search span { flex: 1; text-align: left; }
@media (max-width: 480px) { .search { font-size: 15px; padding: 0 12px; } .search span { white-space: nowrap; } }
@media (max-width: 480px) { .search kbd { display: none; } }
.search kbd {
  padding: 0 8px;
  border-radius: 6px;
  border: 1px solid var(--vp-c-divider);
  font-family: var(--vp-font-family-mono);
  font-size: 13px;
}
.note {
  margin: 16px 0 0;
  font-size: 14px;
  color: var(--vp-c-text-2);
}
.note a { color: var(--vp-c-brand-1); text-decoration: underline; }

.entries {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(240px, 1fr));
  gap: 16px;
  margin-top: 24px;
}
.entry {
  display: flex;
  flex-direction: column;
  gap: 6px;
  padding: 20px;
  border-radius: 20px;
  border: 1px solid var(--vp-c-divider);
  background: var(--vp-c-bg-alt);
  color: inherit;
  text-decoration: none;
  transition: transform 0.2s, border-color 0.2s;
}
.entry:hover { border-color: var(--vp-c-brand-2); transform: translateY(-2px); }
.entry h2 {
  margin: 6px 0 0;
  padding: 0;
  border: 0;
  font-size: 22px;
  font-weight: 800;
}
.question { margin: 0; font-weight: 600; }
.result { margin: 0; font-size: 14px; color: var(--vp-c-text-2); }
.go { margin-top: auto; padding-top: 8px; font-weight: 700; color: var(--vp-c-brand-1); }

.status {
  align-self: flex-start;
  display: inline-flex;
  align-items: center;
  gap: 6px;
  padding: 1px 10px 1px 8px;
  border-radius: 999px;
  border: 1px solid var(--vp-c-divider);
  background: var(--vp-c-bg);
  font-size: 13px;
  font-weight: 600;
}
.dot { width: 8px; height: 8px; border-radius: 50%; }
.offline .dot { background: var(--dex-led-green); }
.optional .dot { background: var(--dex-lens); }

.numbers {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(150px, 1fr));
  gap: 12px;
  margin: 24px 0 0;
}
.numbers div { display: flex; flex-direction: column-reverse; padding: 14px 18px; border-radius: 18px; background: var(--dex-hinge); }
.numbers dt { font-size: 14px; color: #d8d0ce; }
.numbers dd { margin: 0; font-family: var(--vp-font-family-mono); font-size: 26px; line-height: 1.3; color: var(--dex-display); }
.title { margin: 56px 0 6px; font-size: 28px; line-height: 1.2; font-weight: 800; letter-spacing: -0.02em; }
.sub { margin: 0; color: var(--vp-c-text-2); }
.sub a { color: var(--vp-c-brand-1); text-decoration: underline; }
.split { display: grid; gap: 24px; }

@media (min-width: 960px) {
  .split { grid-template-columns: 1fr 320px; align-items: center; gap: 40px; }
}
@media (min-width: 768px) {
  .casing { grid-template-columns: auto 1fr; padding: 32px; }
  .top { flex-direction: column; align-items: center; }
  .lens { width: 120px; height: 120px; }
}
</style>
