import DefaultTheme from 'vitepress/theme'
import type { Theme } from 'vitepress'
import Layout from './Layout.vue'
import HomeDex from './components/HomeDex.vue'
import DexCompare from './components/DexCompare.vue'
import Badge from './components/StatusBadge.vue'
import AppMock from './components/AppMock.vue'
import Cards from './components/Cards.vue'
import CoverageTable from './components/CoverageTable.vue'
import StatCalculator from './components/StatCalculator.vue'
import TypeCalculator from './components/TypeCalculator.vue'
import './style.css'

export default {
  extends: DefaultTheme,
  Layout,
  enhanceApp({ app }) {
    app.component('HomeDex', HomeDex)
    app.component('DexCompare', DexCompare)
    app.component('Status', Badge)
    app.component('AppMock', AppMock)
    app.component('Cards', Cards)
    app.component('CoverageTable', CoverageTable)
    app.component('StatCalculator', StatCalculator)
    app.component('TypeCalculator', TypeCalculator)
  },
} satisfies Theme
