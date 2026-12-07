import DefaultTheme from 'vitepress/theme'
import type { Theme } from 'vitepress'
import HomeDex from './components/HomeDex.vue'
import DexCompare from './components/DexCompare.vue'
import Badge from './components/StatusBadge.vue'
import './style.css'

export default {
  extends: DefaultTheme,
  enhanceApp({ app }) {
    app.component('HomeDex', HomeDex)
    app.component('DexCompare', DexCompare)
    app.component('Status', Badge)
  },
} satisfies Theme
