<script setup lang="ts">
// The type calculator of the app as a small web version.
import { computed, ref, watch } from 'vue'
import { chartOf, eras, typeName, typeStyle, type Era } from '../types'

const era = ref<Era>('gen6plus')
const picked = ref<string[]>(['fire', 'flying'])
const chart = computed(() => chartOf(era.value))
const all = computed(() => Object.keys(chart.value))

// Types that do not exist in an older era are dropped.
watch(all, (types) => {
  picked.value = picked.value.filter((t) => types.includes(t))
})

function toggle(type: string) {
  if (picked.value.includes(type)) picked.value = picked.value.filter((t) => t !== type)
  else picked.value = [...picked.value.slice(-1), type]
}

const groups = computed(() => {
  if (!picked.value.length) return []
  const by = new Map<number, string[]>()
  for (const attack of all.value) {
    const f = picked.value.reduce((x, d) => x * (chart.value[attack][d] ?? 1), 1)
    by.set(f, [...(by.get(f) ?? []), attack])
  }
  const labels: [number, string, string][] = [
    [4, '×4', 'Very weak to'],
    [2, '×2', 'Weak to'],
    [0.5, '×½', 'Resistant to'],
    [0.25, '×¼', 'Very resistant to'],
    [0, '×0', 'Immune to'],
  ]
  return labels
    .filter(([f]) => by.has(f))
    .map(([f, factor, label]) => ({ factor, label, types: by.get(f)! }))
})
</script>

<template>
  <section class="tool" aria-label="Type calculator">
    <div class="eras" role="group" aria-label="Rules of">
      <button
        v-for="e in eras"
        :key="e.key"
        type="button"
        :aria-pressed="era === e.key"
        @click="era = e.key"
      >
        {{ e.label }}
      </button>
    </div>
    <p class="hint">Choose one or two types of the defending Pokémon.</p>
    <div class="types">
      <button
        v-for="t in all"
        :key="t"
        type="button"
        class="type"
        :style="typeStyle(t)"
        :aria-pressed="picked.includes(t)"
        @click="toggle(t)"
      >
        {{ typeName(t) }}
      </button>
    </div>
    <dl class="result" aria-live="polite">
      <div v-for="g in groups" :key="g.factor" class="row">
        <dt><span class="factor">{{ g.factor }}</span>{{ g.label }}</dt>
        <dd>
          <span v-for="t in g.types" :key="t" class="type" :style="typeStyle(t)">{{ typeName(t) }}</span>
        </dd>
      </div>
      <p v-if="!groups.length" class="hint">Nothing chosen yet.</p>
    </dl>
  </section>
</template>

<style scoped>
.tool {
  margin: 20px 0;
  padding: 20px;
  border-radius: 24px;
  border: 1px solid var(--vp-c-divider);
  background: var(--vp-c-bg-alt);
}
.eras { display: flex; flex-wrap: wrap; gap: 8px; }
.eras button {
  min-height: 36px;
  padding: 0 14px;
  border-radius: 999px;
  border: 1px solid var(--vp-c-divider);
  font-size: 14px;
  font-weight: 600;
}
.eras button[aria-pressed='true'] {
  background: var(--dex-red-dark);
  border-color: var(--dex-red-dark);
  color: #fff;
}
.hint { margin: 14px 0 8px !important; font-size: 14px; color: var(--vp-c-text-2); }
.types { display: grid; grid-template-columns: repeat(auto-fill, minmax(92px, 1fr)); gap: 8px; }
.type {
  padding: 0 12px;
  border-radius: 999px;
  font-size: 13px;
  font-weight: 700;
  line-height: 28px;
  text-align: center;
}
button.type { min-height: 36px; border: 3px solid transparent; }
button.type[aria-pressed='true'] { border-color: var(--vp-c-text-1); }
button.type[aria-pressed='true']::before { content: '✓ '; }
.result { margin: 18px 0 0 !important; }
.row {
  display: grid;
  grid-template-columns: 190px 1fr;
  gap: 8px 16px;
  padding: 12px 0;
  border-top: 1px solid var(--vp-c-divider);
}
dt { display: flex; align-items: center; gap: 10px; margin: 0; font-weight: 700; font-size: 15px; }
.factor {
  min-width: 42px;
  padding: 2px 8px;
  border-radius: 8px;
  background: var(--dex-hinge);
  color: var(--dex-display);
  font-family: var(--vp-font-family-mono);
  text-align: center;
}
dd { display: flex; flex-wrap: wrap; gap: 6px; margin: 0; }
@media (max-width: 560px) { .row { grid-template-columns: 1fr; } }
</style>
