import { join } from 'node:path'
import type { ChildEntry } from '@shared/ipc-contract'
import { expandPath } from '../domain/safety'
import { measurePath } from './du'

const ELECTRON_CACHE_SUBDIRS = [
  'Cache',
  'Code Cache',
  'GPUCache',
  'DawnCache',
  'Service Worker/CacheStorage',
  'Service Worker/ScriptCache',
] as const

export type AppCacheTarget = {
  id: string
  label: string
  base: string
  note?: string
}

export const cacheSubpaths = (base: string): string[] =>
  ELECTRON_CACHE_SUBDIRS.map((sub) => join(expandPath(base), sub))

export async function measureAppCache(base: string): Promise<ChildEntry[]> {
  const sizes = await Promise.all(cacheSubpaths(base).map((p) => measurePath(p)))
  return sizes.flatMap((size, index) =>
    size.exists && size.bytes > 0
      ? [{ name: ELECTRON_CACHE_SUBDIRS[index]!, path: size.path, bytes: size.bytes, isDirectory: true }]
      : []
  )
}
