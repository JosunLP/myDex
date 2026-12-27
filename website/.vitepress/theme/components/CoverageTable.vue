<script setup lang="ts">
// Coverage per game, straight from the catalog build
// (tools/data_pipeline writes data/coverage.json).
import { computed, ref } from 'vue'
import coverage from '../../data/coverage.json'

type Group = (typeof coverage.groups)[number] & { expansion?: boolean }
const generation = ref(0)
const generations = [...new Set(coverage.groups.map((g) => g.generation))]
const groups = computed(() =>
  (coverage.groups as Group[]).filter((g) => !generation.value || g.generation === generation.value),
)
const columns = [
  { key: 'moves', label: 'Learnset entries', inherited: true },
  { key: 'encounters', label: 'Encounters', inherited: false },
  { key: 'entries', label: 'Pokédex entries', inherited: true },
  { key: 'held', label: 'Pokémon with held items', inherited: false },
] as const

const format = (n: number) => n.toLocaleString('en')
</script>

<template>
  <div class="coverage">
    <div class="filter" role="group" aria-label="Generation">
      <button type="button" :aria-pressed="generation === 0" @click="generation = 0">All</button>
      <button
        v-for="g in generations"
        :key="g"
        type="button"
        :aria-pressed="generation === g"
        @click="generation = g"
      >
        Gen {{ g }}
      </button>
    </div>
    <table>
      <thead>
        <tr>
          <th scope="col">Game</th>
          <th scope="col">Pokémon and forms</th>
          <th v-for="c in columns" :key="c.key" scope="col">{{ c.label }}</th>
        </tr>
      </thead>
      <tbody>
        <tr v-for="g in groups" :key="g.id">
          <th scope="row">{{ g.names.join(' / ') }}</th>
          <td>{{ format(g.pokemon) }}</td>
          <td v-for="c in columns" :key="c.key">
            <template v-if="g[c.key]">{{ format(g[c.key]) }}</template>
            <span v-else-if="g.expansion && c.inherited" class="base">as base game</span>
            <span v-else-if="c.key === 'held' && g.generation === 1" class="base">not in the game</span>
            <span v-else class="gap">Data gap</span>
          </td>
        </tr>
      </tbody>
    </table>
    <p class="source">
      Catalog <code>{{ coverage.revision }}</code>: {{ format(coverage.totals.species) }} species,
      {{ format(coverage.totals.forms) }} forms, {{ format(coverage.totals.moves) }} moves,
      {{ format(coverage.totals.abilities) }} abilities, {{ format(coverage.totals.items) }} items.
    </p>
  </div>
</template>

<style scoped>
.filter { display: flex; flex-wrap: wrap; gap: 6px; margin: 16px 0 0; }
.filter button {
  min-height: 34px;
  padding: 0 12px;
  border-radius: 999px;
  border: 1px solid var(--vp-c-divider);
  font-size: 14px;
  font-weight: 600;
}
.filter button[aria-pressed='true'] {
  background: var(--dex-red-dark);
  border-color: var(--dex-red-dark);
  color: #fff;
}
tbody th { text-align: left; font-weight: 600; color: var(--vp-c-text-1); }
td { font-variant-numeric: tabular-nums; }
.gap, .base { font-size: 13px; white-space: nowrap; }
.gap::before {
  content: '';
  display: inline-block;
  width: 8px;
  height: 8px;
  margin-right: 6px;
  border-radius: 50%;
  background: var(--dex-led-yellow);
}
.base { color: var(--vp-c-text-2); }
.source { font-size: 14px; color: var(--vp-c-text-2); }
</style>
