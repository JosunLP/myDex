<script setup lang="ts">
// Link cards for overview pages. Icons are own line drawings (24×24 paths).
import { withBase } from 'vitepress'

defineProps<{ items: { title: string; text: string; link?: string; icon?: string }[] }>()

const icons: Record<string, string> = {
  dex: 'M4 5h16v14H4zM4 9h16M8 13h4M8 16h8',
  page: 'M6 3h9l4 4v14H6zM15 3v4h4M9 12h7M9 16h7',
  filter: 'M4 6h16M7 12h10M10 18h4',
  book: 'M5 4h6a2 2 0 0 1 2 2v14a2 2 0 0 0-2-2H5zM21 4h-6a2 2 0 0 0-2 2v14a2 2 0 0 1 2-2h6z',
  heart: 'M12 20S4 15 4 9.5A4.2 4.2 0 0 1 12 7a4.2 4.2 0 0 1 8 2.5C20 15 12 20 12 20z',
  team: 'M8 11a3 3 0 1 0 0-6 3 3 0 0 0 0 6zM3 19a5 5 0 0 1 10 0M16 11a2.5 2.5 0 1 0 0-5M15.5 14.2A4.5 4.5 0 0 1 21 19',
  shield: 'M12 3l8 3v6c0 5-3.5 8-8 9-4.5-1-8-4-8-9V6zM9 12l2 2 4-4',
  cast: 'M4 5h16v11H4zM9 20h6M12 16v4',
  help: 'M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18zM9.5 9.5a2.5 2.5 0 1 1 3.5 2.3c-.7.3-1 .8-1 1.7M12 16.5v.5',
  chart: 'M4 20h16M7 20v-7M12 20V5M17 20v-10',
  key: 'M4 7h16v10H4zM7 10h.01M11 10h.01M15 10h.01M8 14h8',
  sync: 'M5 12a7 7 0 0 1 12-5l2 2M19 12a7 7 0 0 1-12 5l-2-2M19 5v4h-4M5 19v-4h4',
  gap: 'M12 4l9 16H3zM12 10v4M12 17v.5',
  bag: 'M6 8h12l1 12H5zM9 8V7a3 3 0 0 1 6 0v1',
  code: 'M9 7l-5 5 5 5M15 7l5 5-5 5',
}
</script>

<template>
  <div class="cards">
    <component
      :is="c.link ? 'a' : 'div'"
      v-for="c in items"
      :key="c.title"
      class="card"
      :href="c.link ? withBase(c.link) : undefined"
    >
      <span v-if="c.icon" class="icon" aria-hidden="true">
        <svg viewBox="0 0 24 24" width="22" height="22"><path :d="icons[c.icon]" /></svg>
      </span>
      <span class="body">
        <strong>{{ c.title }}</strong>
        <span class="text">{{ c.text }}</span>
      </span>
    </component>
  </div>
</template>

<style scoped>
.cards {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(250px, 1fr));
  gap: 12px;
  margin: 20px 0;
}
.card {
  display: flex;
  gap: 14px;
  padding: 16px;
  border-radius: 18px;
  background: var(--vp-c-bg-alt);
  border: 1px solid var(--vp-c-divider);
  color: var(--vp-c-text-1) !important;
  text-decoration: none !important;
  transition: border-color 0.2s, transform 0.2s;
}
a.card:hover { border-color: var(--section); transform: translateY(-2px); }
.icon {
  flex: none;
  display: grid;
  place-items: center;
  width: 42px;
  height: 42px;
  border-radius: 14px;
  background: var(--section-soft);
  color: var(--section-text);
}
.icon path {
  fill: none;
  stroke: currentColor;
  stroke-width: 1.9;
  stroke-linecap: round;
  stroke-linejoin: round;
}
.body { display: flex; flex-direction: column; gap: 2px; }
.body strong { font-weight: 800; }
.text { font-size: 14px; line-height: 1.5; color: var(--vp-c-text-2); font-weight: 400; }
</style>
