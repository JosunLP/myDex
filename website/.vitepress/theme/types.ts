import charts from '../data/type_charts.json'

// Colours as in the app (apps/pokedex/lib/app/theme.dart); the charts are
// written by the data pipeline from packages/game_rules.
export const typeColors: Record<string, string> = {
  normal: '#a8a77a', fire: '#ee8130', water: '#6390f0', electric: '#f7d02c', grass: '#7ac74c',
  ice: '#96d9d6', fighting: '#c22e28', poison: '#a33ea1', ground: '#e2bf65', flying: '#a98ff3',
  psychic: '#f95587', bug: '#a6b91a', rock: '#b6a136', ghost: '#735797', dragon: '#6f35fc',
  dark: '#705746', steel: '#b7b7ce', fairy: '#d685ad',
}

export const eras = [
  { key: 'gen6plus', label: 'X/Y and later' },
  { key: 'gen2to5', label: 'Gold/Silver to Black 2/White 2' },
  { key: 'gen1', label: 'Red/Blue/Yellow' },
] as const
export type Era = (typeof eras)[number]['key']

type Chart = Record<string, Record<string, number>>
export const chartOf = (era: Era) => charts[era] as unknown as Chart

export const typeName = (key: string) => key[0].toUpperCase() + key.slice(1)

/** Black or white text, whichever contrasts more with the type's colour. */
export function onColor(key: string): string {
  const [r, g, b] = [1, 3, 5].map((i) => {
    const c = parseInt(typeColors[key].slice(i, i + 2), 16) / 255
    return c <= 0.04045 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4
  })
  const l = 0.2126 * r + 0.7152 * g + 0.0722 * b
  return 1.05 / (l + 0.05) > (l + 0.05) / 0.05 ? '#fff' : '#141112'
}

export const typeStyle = (key: string) => ({ background: typeColors[key], color: onColor(key) })
