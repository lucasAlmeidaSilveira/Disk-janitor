const UNITS = ['B', 'KB', 'MB', 'GB', 'TB'] as const

export function formatBytes(bytes: number, fractionDigits = 1): string {
  if (!Number.isFinite(bytes) || bytes <= 0) return '0 B'
  const exponent = Math.min(Math.floor(Math.log10(bytes) / 3), UNITS.length - 1)
  const value = bytes / 10 ** (exponent * 3)
  const digits = exponent === 0 ? 0 : fractionDigits
  return `${value.toFixed(digits)} ${UNITS[exponent]}`
}

export function formatPercent(value: number, total: number): string {
  if (total <= 0) return '0%'
  return `${Math.round((value / total) * 100)}%`
}

const dateFormatter = new Intl.DateTimeFormat('pt-BR', {
  dateStyle: 'short',
  timeStyle: 'short',
})

export function formatPath(path: string): string {
  return path.replace(/^\/Users\/[^/]+(?=\/|$)/, '~')
}

export function formatDate(iso: string | undefined): string {
  if (!iso) return '—'
  return dateFormatter.format(new Date(iso))
}

const relativeFormatter = new Intl.RelativeTimeFormat('pt-BR', { numeric: 'auto' })

export function formatAge(iso: string): string {
  const days = Math.floor((Date.now() - new Date(iso).getTime()) / 86_400_000)
  if (days < 30) return relativeFormatter.format(-days, 'day')
  if (days < 365) return relativeFormatter.format(-Math.floor(days / 30), 'month')
  return relativeFormatter.format(-Math.floor(days / 365), 'year')
}
