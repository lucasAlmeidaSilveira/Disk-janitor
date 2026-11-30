import { tryRun } from './shell'

export async function readLastUsedDate(path: string): Promise<Date | null> {
  const result = await tryRun('mdls', ['-raw', '-name', 'kMDItemLastUsedDate', path], {
    timeoutMs: 5_000,
  })
  if (!result) return null
  const value = result.stdout.trim()
  if (!value || value === '(null)') return null
  const date = new Date(value)
  return Number.isNaN(date.getTime()) ? null : date
}
