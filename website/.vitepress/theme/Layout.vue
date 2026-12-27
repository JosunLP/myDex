<script setup lang="ts">
// The default layout plus a colour and a label per section, like the app
// colours a Pokémon page by type.
import { computed } from 'vue'
import { useData } from 'vitepress'
import DefaultTheme from 'vitepress/theme'

const { page } = useData()
const sections: Record<string, string> = {
  use: 'Use myDex',
  install: 'Install',
  'self-host': 'Self-host sync',
  develop: 'Contribute',
}
const section = computed(() => page.value.relativePath.split('/')[0].replace('.md', ''))
</script>

<template>
  <div :data-section="section">
    <DefaultTheme.Layout>
      <template #doc-before>
        <p v-if="sections[section]" class="section-chip">{{ sections[section] }}</p>
      </template>
    </DefaultTheme.Layout>
  </div>
</template>
