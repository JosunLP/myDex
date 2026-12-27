<script setup lang="ts">
// Shows what the "Min." and "Max." tabs of the stats panel mean. Formula of
// Generation 3 and later (packages/game_rules).
import { computed, ref } from 'vue'

const base = ref(100)
const hp = ref(false)

function stat(level: number, iv: number, ev: number, nature: number) {
  const core = Math.floor(((2 * base.value + iv + Math.floor(ev / 4)) * level) / 100)
  return hp.value ? core + level + 10 : Math.floor(((core + 5) * nature) / 10)
}
const rows = computed(() =>
  [50, 100].map((level) => ({
    level,
    min: stat(level, 0, 0, 9),
    max: stat(level, 31, 252, 11),
  })),
)
</script>

<template>
  <section class="calc" aria-label="Stat range">
    <label for="base-stat">Base stat <output>{{ base }}</output></label>
    <input id="base-stat" v-model.number="base" type="range" min="5" max="255" />
    <label class="check"><input v-model="hp" type="checkbox" /> This is HP</label>
    <div class="rows" aria-live="polite">
      <div v-for="r in rows" :key="r.level" class="row">
        <span class="lv">Lv. {{ r.level }}</span>
        <span class="bar" aria-hidden="true">
          <span :style="{ left: `${r.min / 7.2}%`, width: `${(r.max - r.min) / 7.2}%` }" />
        </span>
        <span class="num">{{ r.min }} – {{ r.max }}</span>
      </div>
    </div>
  </section>
</template>

<style scoped>
.calc {
  margin: 20px 0;
  padding: 20px;
  border-radius: 24px;
  border: 1px solid var(--vp-c-divider);
  background: var(--vp-c-bg-alt);
}
label { display: block; font-weight: 700; }
output, .num { font-family: var(--vp-font-family-mono); font-weight: 700; }
input[type='range'] { width: 100%; margin: 10px 0; accent-color: var(--dex-red); }
.check { font-weight: 400; font-size: 15px; }
.check input { accent-color: var(--dex-red); }
.rows { margin-top: 12px; }
.row { display: grid; grid-template-columns: 60px 1fr 96px; align-items: center; gap: 12px; min-height: 36px; }
.lv { font-weight: 600; }
.num { text-align: right; }
.bar { position: relative; height: 12px; border-radius: 6px; background: var(--vp-c-divider); }
.bar span {
  position: absolute;
  top: 0;
  bottom: 0;
  border-radius: 6px;
  background: linear-gradient(90deg, var(--dex-led-yellow), var(--dex-led-green));
}
</style>
