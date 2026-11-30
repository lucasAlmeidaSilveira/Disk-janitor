import { readdir, stat } from 'node:fs/promises'
import { basename, join } from 'node:path'
import type { ChildEntry } from '@shared/ipc-contract'
import { expandPath } from '../domain/safety'
import { tryRun } from './shell'

const INDEX_PLIST = '~/Library/Application Support/com.apple.wallpaper/Store/Index.plist'

const UUID_PATTERN = /[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12}/gi
const DATA_NODE = /<data>([\s\S]*?)<\/data>/g
const AERIALS_PROVIDER = 'com.apple.wallpaper.choice.aerials'

// null means the active wallpaper could not be determined
async function activeWallpaperIds(): Promise<Set<string> | null> {
  // plutil can't convert this plist to JSON (it holds <data> and <date> nodes), so read it as XML
  const result = await tryRun('plutil', ['-convert', 'xml1', '-o', '-', expandPath(INDEX_PLIST)])
  if (!result) return null

  // each choice keeps its asset id in a nested binary plist, base64-encoded inside a <data> node
  const embedded = [...result.stdout.matchAll(DATA_NODE)].map((match) =>
    Buffer.from(match[1]!, 'base64').toString('latin1')
  )
  const ids = new Set(
    [result.stdout, ...embedded]
      .flatMap((text) => text.match(UUID_PATTERN) ?? [])
      .map((id) => id.toUpperCase())
  )

  if (ids.size === 0 && result.stdout.includes(AERIALS_PROVIDER)) return null
  return ids
}

export async function listInactiveWallpapers(directory: string): Promise<ChildEntry[]> {
  const active = await activeWallpaperIds()
  // unknown active wallpaper: be conservative and preserve everything
  if (!active) return []

  const entries = await readdir(directory).catch(() => [])
  const targets: ChildEntry[] = []
  await Promise.all(
    entries.map(async (entry) => {
      if (active.has(basename(entry, '.mov').toUpperCase())) return
      const path = join(directory, entry)
      const stats = await stat(path).catch(() => null)
      if (!stats) return
      targets.push({
        name: entry,
        path,
        bytes: stats.blocks * 512,
        isDirectory: stats.isDirectory(),
      })
    })
  )
  return targets.sort((a, b) => b.bytes - a.bytes)
}
