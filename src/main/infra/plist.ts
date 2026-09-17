import { readFile } from 'node:fs/promises'
import { tryRun } from './shell'

const BINARY_PLIST_MAGIC = 'bplist'

export async function readPlistAsXml(path: string): Promise<string | null> {
  const raw = await readFile(path).catch(() => null)
  if (!raw) return null
  if (raw.subarray(0, BINARY_PLIST_MAGIC.length).toString('latin1') !== BINARY_PLIST_MAGIC) {
    return raw.toString('utf8')
  }
  const converted = await tryRun('plutil', ['-convert', 'xml1', '-o', '-', path], {
    timeoutMs: 5_000,
  })
  return converted?.stdout ?? null
}

const escapeKey = (key: string) => key.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')

export function plistString(xml: string, key: string): string | null {
  const match = xml.match(new RegExp(`<key>${escapeKey(key)}</key>\\s*<string>([^<]*)</string>`))
  return match?.[1]?.trim() || null
}

export function plistFirstArrayString(xml: string, key: string): string | null {
  const match = xml.match(
    new RegExp(`<key>${escapeKey(key)}</key>\\s*<array>\\s*<string>([^<]*)</string>`)
  )
  return match?.[1]?.trim() || null
}
