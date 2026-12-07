<script setup lang="ts">
// Own comparison graphic (no game artwork): one Pokémon, three ways to look at it.
const columns = [
  {
    title: 'International Pokédex',
    tag: 'Default',
    number: '#0025',
    numberLabel: 'National number',
    lines: [
      'Every Pokémon of every generation',
      'Newest data – the game it comes from is shown',
      'Sorted by national number',
    ],
  },
  {
    title: 'Game: Scarlet / Violet',
    tag: 'All in game',
    number: '#0025',
    numberLabel: 'National number',
    lines: [
      'Only Pokémon you can have in this game',
      'Types, stats, moves exactly as in this game',
      'Locations and how to obtain them in this game',
    ],
  },
  {
    title: 'Regional Pokédex: Paldea',
    tag: 'Game order',
    number: '#074',
    numberLabel: 'Paldea number',
    lines: [
      'The game’s own list and numbering',
      'Same data as the game context',
      'Games with several Pokédexes offer each one',
    ],
  },
]
</script>

<template>
  <figure class="compare">
    <figcaption>
      One example – Pikachu – in the three views. The data context changes the values; the
      regional Pokédex only changes the list and the number.
    </figcaption>
    <ol class="cols">
      <li v-for="(c, i) in columns" :key="c.title" class="col">
        <span class="step" aria-hidden="true">{{ i + 1 }}</span>
        <h3>{{ c.title }}</h3>
        <p class="tag">{{ c.tag }}</p>
        <p class="number"><span class="screen">{{ c.number }}</span> {{ c.numberLabel }}</p>
        <ul>
          <li v-for="l in c.lines" :key="l">{{ l }}</li>
        </ul>
      </li>
    </ol>
  </figure>
</template>

<style scoped>
.compare { margin: 24px 0; }
figcaption { margin-bottom: 12px; color: var(--vp-c-text-2); font-size: 14px; }
.cols {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(200px, 1fr));
  gap: 12px;
  margin: 0;
  padding: 0;
  list-style: none;
}
.col {
  position: relative;
  margin: 0;
  padding: 16px;
  border-radius: 16px;
  border: 1px solid var(--vp-c-divider);
  background: var(--vp-c-bg-alt);
}
.col:first-child { border-color: var(--dex-red); }
.step {
  position: absolute;
  top: 12px;
  right: 12px;
  width: 26px;
  height: 26px;
  border-radius: 50%;
  display: grid;
  place-items: center;
  background: var(--dex-red);
  color: #fff;
  font-weight: 800;
  font-size: 14px;
}
h3 { margin: 0 32px 2px 0 !important; font-size: 16px; font-weight: 800; }
.tag { margin: 0 0 10px !important; font-size: 13px; color: var(--vp-c-text-2); }
.number { margin: 0 0 8px !important; font-size: 13px; }
.screen {
  display: inline-block;
  padding: 1px 8px;
  border-radius: 6px;
  background: var(--dex-hinge);
  color: var(--dex-display);
  font-family: var(--vp-font-family-mono);
  font-weight: 700;
}
ul { margin: 0 !important; padding-left: 18px !important; font-size: 14px; }
li li { margin: 2px 0 !important; }
</style>
