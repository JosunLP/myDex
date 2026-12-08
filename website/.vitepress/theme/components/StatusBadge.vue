<script setup lang="ts">
// A status label that is always text first; the dot only repeats it.
defineProps<{ kind: 'offline' | 'optional' | 'gap' | 'done' | 'verified' | 'package' | 'open' }>()
const labels: Record<string, string> = {
  offline: 'Offline',
  optional: 'Optional',
  gap: 'Data gap',
  done: 'Implemented',
  verified: 'Checked on device',
  package: 'Available as package',
  open: 'Open',
}
</script>

<template>
  <span class="status" :class="kind"><span class="dot" aria-hidden="true" />{{ labels[kind] }}</span>
</template>

<style scoped>
.status {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  padding: 1px 10px 1px 8px;
  border-radius: 999px;
  border: 1px solid var(--vp-c-divider);
  background: var(--vp-c-bg-soft);
  font-size: 13px;
  font-weight: 600;
  line-height: 22px;
  white-space: nowrap;
  vertical-align: middle;
}
.dot { width: 8px; height: 8px; border-radius: 50%; background: var(--vp-c-text-3); }
.offline .dot, .done .dot, .verified .dot { background: var(--dex-led-green); }
.optional .dot, .package .dot { background: var(--dex-lens); }
.gap .dot, .open .dot { background: var(--dex-led-yellow); }
</style>
