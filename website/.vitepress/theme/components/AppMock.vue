<script setup lang="ts">
// A drawn sketch of the app, not a screenshot: no game artwork in the handbook.
// Values: Charizard in the International Pokédex.
import { ref } from 'vue'
import { typeStyle } from '../types'

const props = defineProps<{ caption?: string }>()
const tabs = ['Info', 'Moves', 'Gallery', 'Teams'] as const
const tab = ref<(typeof tabs)[number]>('Info')
const stats = [
  ['HP', 78], ['Attack', 84], ['Defence', 78], ['Sp. Atk', 109], ['Sp. Def', 85], ['Speed', 100],
] as const
const moves = [
  ['Flamethrower', 'fire', '90'], ['Air Slash', 'flying', '75'], ['Dragon Claw', 'dragon', '80'],
  ['Flare Blitz', 'fire', '120'],
] as const
</script>

<template>
  <figure class="mock">
    <div class="phone">
      <div class="head">
        <div class="bar"><span>‹</span><span class="pill">International</span><span>♡</span></div>
        <p class="num">#0006</p>
        <p class="name">Charizard</p>
        <p class="cat">Flame Pokémon</p>
        <div class="badges">
          <span :style="typeStyle('fire')">Fire</span><span :style="typeStyle('flying')">Flying</span>
        </div>
        <svg class="disc" viewBox="0 0 100 100" aria-hidden="true">
          <circle cx="50" cy="50" r="48" fill="#fff" opacity=".9" />
          <circle cx="50" cy="50" r="34" fill="none" stroke="#ee8130" stroke-width="5" opacity=".5" />
          <path d="M50 24c9 11 15 18 15 28a15 15 0 0 1-30 0c0-6 4-9 6-14 3 3 4 5 5 7 3-6 4-12 4-21z" fill="#ee8130" />
        </svg>
      </div>
      <div class="tabs" role="group" aria-label="Tabs of the Pokémon page">
        <button v-for="t in tabs" :key="t" type="button" :aria-pressed="tab === t" @click="tab = t">{{ t }}</button>
      </div>
      <div class="content">
        <template v-if="tab === 'Info'">
          <div v-for="[label, value] in stats" :key="label" class="stat">
            <span>{{ label }}</span><b>{{ value }}</b>
            <i aria-hidden="true"><i :style="{ width: `${value / 1.6}%` }" /></i>
          </div>
        </template>
        <template v-else-if="tab === 'Moves'">
          <div v-for="[name, type, power] in moves" :key="name" class="move">
            <span class="dot" :style="{ background: typeStyle(type).background }" aria-hidden="true" />{{ name }}<b>{{ power }}</b>
          </div>
        </template>
        <div v-else-if="tab === 'Gallery'" class="grid" aria-label="Normal and shiny image per game">
          <span v-for="i in 6" :key="i" aria-hidden="true">{{ i % 2 ? 'Normal' : 'Shiny' }}</span>
        </div>
        <template v-else>
          <div class="team">Team in Red<b>4 of 6 slots</b></div>
          <div class="team">Add to a team<b>+</b></div>
        </template>
      </div>
    </div>
    <figcaption v-if="props.caption">{{ props.caption }}</figcaption>
  </figure>
</template>

<style scoped>
.mock { width: 100%; max-width: 300px; margin: 24px auto; }
.phone {
  overflow: hidden;
  border-radius: 36px;
  border: 8px solid var(--dex-hinge);
  background: var(--vp-c-bg);
  box-shadow: 0 24px 48px -24px rgba(0, 0, 0, 0.55);
}
.phone p { margin: 0 !important; }
.head {
  position: relative;
  padding: 14px 18px 18px;
  border-radius: 0 0 28px 28px;
  background: linear-gradient(150deg, #f49a55, #ee8130);
  color: #141112;
}
.bar { display: flex; justify-content: space-between; align-items: center; font-size: 18px; }
.pill { padding: 0 12px; border-radius: 99px; background: rgba(255, 255, 255, 0.4); font-size: 12px; font-weight: 700; line-height: 24px; }
.num { padding-top: 8px; font-family: var(--vp-font-family-mono); font-size: 13px; line-height: 1.4; }
.name { font-size: 26px; font-weight: 800; line-height: 1.2; }
.cat { font-size: 13px; line-height: 1.5; }
.badges { display: flex; gap: 6px; margin-top: 8px; }
.badges span { padding: 0 10px; border-radius: 99px; border: 1.5px solid rgba(255, 255, 255, 0.8); font-size: 12px; font-weight: 700; line-height: 22px; }
.disc { position: absolute; right: 14px; bottom: 14px; width: 92px; }
.tabs { display: flex; padding: 8px 8px 0; }
.tabs button { flex: 1; min-height: 34px; font-size: 13px; font-weight: 700; color: var(--vp-c-text-2); border-bottom: 3px solid transparent; }
.tabs button[aria-pressed='true'] { color: var(--vp-c-text-1); border-color: #ee8130; }
.content { height: 212px; padding: 14px 18px; font-size: 13px; }
.stat { display: grid; grid-template-columns: 62px 30px 1fr; align-items: center; height: 30px; }
.stat > i { display: block; height: 8px; border-radius: 4px; background: var(--vp-c-divider); }
.stat i i { display: block; height: 8px; border-radius: 4px; background: #ee8130; }
.move, .team { display: flex; align-items: center; gap: 10px; height: 44px; border-bottom: 1px solid var(--vp-c-divider); }
.move b, .team b { margin-left: auto; }
.dot { width: 14px; height: 14px; border-radius: 50%; }
.grid { display: grid; grid-template-columns: 1fr 1fr; gap: 8px; }
.grid span { display: grid; place-items: center; height: 54px; border-radius: 12px; background: var(--vp-c-bg-soft); color: var(--vp-c-text-2); }
figcaption { margin-top: 10px; font-size: 14px; text-align: center; color: var(--vp-c-text-2); }
</style>
