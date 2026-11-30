import { lstat, readdir } from 'node:fs/promises'
import { join } from 'node:path'
import type { ChildEntry, ChildrenResult } from '@shared/ipc-contract'
import { run } from './shell'

const KIB = 1024
const MAX_CHILDREN = 40
const DU_LINE = /^(\d+)\t(.+)$/

const measureSubdirectories = async (directory: string): Promise<Map<string, number>> => {
  let stdout: string
  try {
    stdout = (
      await run('du', ['-k', '-d', '1', directory], {
        timeoutMs: 60_000,
        maxBufferBytes: 32 * 1024 * 1024,
      })
    ).stdout
  } catch (err) {
    // du exits non-zero when any entry is unreadable but still prints everything it could measure
    const partial = (err as { stdout?: unknown }).stdout
    stdout = typeof partial === 'string' ? partial : ''
  }

  const bytesByPath = new Map<string, number>()
  for (const line of stdout.split('\n')) {
    const match = line.match(DU_LINE)
    if (match) bytesByPath.set(match[2]!, Number(match[1]) * KIB)
  }
  return bytesByPath
}

export async function listChildren(directory: string): Promise<ChildrenResult> {
  const [dirents, subdirectoryBytes] = await Promise.all([
    readdir(directory, { withFileTypes: true }),
    measureSubdirectories(directory),
  ])

  const children: ChildEntry[] = await Promise.all(
    dirents.map(async (dirent) => {
      const path = join(directory, dirent.name)
      if (dirent.isDirectory()) {
        return { name: dirent.name, path, bytes: subdirectoryBytes.get(path) ?? 0, isDirectory: true }
      }
      const stats = await lstat(path).catch(() => null)
      return { name: dirent.name, path, bytes: (stats?.blocks ?? 0) * 512, isDirectory: false }
    })
  )

  children.sort((a, b) => b.bytes - a.bytes)
  const entries = children.slice(0, MAX_CHILDREN)
  return { entries, hiddenCount: children.length - entries.length }
}
