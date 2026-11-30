import { stat } from 'node:fs/promises'
import { homedir } from 'node:os'
import { basename } from 'node:path'
import type { ScanItem } from '@shared/ipc-contract'
import { tryRun } from './shell'
import { readLastUsedDate } from './spotlight'

const MIN_BYTES = 500 * 1024 * 1024
const MAX_ITEMS = 30

const SKIP_PATTERNS: RegExp[] = [
  /\/node_modules\//,
  /\/\.git\//,
  /\/\.venv\//,
  /\/venv\//,
  /\/__pycache__\//,
  /\/\.(app|photoslibrary|musiclibrary|imovielibrary|framework|bundle|kext|pkg)\//i,
  /\/Library\/Containers\/com\.docker\.docker\//,
  /\/Library\/CloudStorage\//,
]

const shouldSkip = (path: string): boolean => SKIP_PATTERNS.some((re) => re.test(path))

export type LargeFilesScan = {
  items: ScanItem[]
  hiddenCount: number
  errors: Array<{ path: string; message: string }>
}

export async function scanLargeFiles(
  isCoveredElsewhere: (path: string) => boolean
): Promise<LargeFilesScan> {
  const home = homedir()
  const query = `kMDItemFSSize > ${MIN_BYTES}`
  const result = await tryRun('mdfind', ['-onlyin', home, query], { timeoutMs: 30_000 })
  if (!result) {
    return {
      items: [],
      hiddenCount: 0,
      errors: [{ path: home, message: 'Spotlight (mdfind) falhou ou demorou demais para responder.' }],
    }
  }

  const paths = result.stdout
    .trim()
    .split('\n')
    .filter((line) => line && !shouldSkip(line) && !isCoveredElsewhere(line))

  const found: Array<{ path: string; bytes: number; modified: Date }> = []
  await Promise.all(
    paths.map(async (path) => {
      const stats = await stat(path).catch(() => null)
      if (!stats || !stats.isFile()) return
      found.push({ path, bytes: stats.blocks * 512, modified: stats.mtime })
    })
  )

  found.sort((a, b) => b.bytes - a.bytes)
  const top = found.slice(0, MAX_ITEMS)

  const items = await Promise.all(
    top.map(async ({ path, bytes, modified }): Promise<ScanItem> => {
      const lastUsed = await readLastUsedDate(path)
      return {
        id: `lf:${path}`,
        label: basename(path),
        path,
        kind: 'file',
        bytes,
        lastModified: modified.toISOString(),
        ...(lastUsed ? { lastUsed: lastUsed.toISOString() } : {}),
        cleanable: true,
      }
    })
  )

  return { items, hiddenCount: found.length - top.length, errors: [] }
}
