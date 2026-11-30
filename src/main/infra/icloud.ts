import { readdir, realpath, stat } from 'node:fs/promises'
import { join } from 'node:path'
import { assertAllowed, expandPath } from '../domain/safety'
import { run } from './shell'

// The iPhone's WhatsApp backup lands in this iCloud Drive container and gets downloaded to the Mac
export const WHATSAPP_CONTAINER_DIR = '~/Library/Mobile Documents/57T9237FN3~net~whatsapp~WhatsApp'
const ACCOUNTS_DIR = 'Accounts'
const BACKUP_DIR = 'backup'

type LocalCopy = { path: string; bytes: number }

export type WhatsAppBackup = { account: string; path: string; bytes: number }

// An evicted file stays listed but holds no blocks, so only files with blocks are local copies
const listLocalCopies = async (directory: string): Promise<LocalCopy[]> => {
  const entries = await readdir(directory).catch(() => [])
  const copies = await Promise.all(
    entries.map(async (entry): Promise<LocalCopy[]> => {
      const path = join(directory, entry)
      const stats = await stat(path).catch(() => null)
      return stats?.isFile() && stats.blocks > 0 ? [{ path, bytes: stats.blocks * 512 }] : []
    })
  )
  return copies.flat()
}

export async function listWhatsAppBackups(): Promise<WhatsAppBackup[]> {
  const root = join(expandPath(WHATSAPP_CONTAINER_DIR), ACCOUNTS_DIR)
  const accounts = await readdir(root, { withFileTypes: true }).catch(() => [])
  const backups = await Promise.all(
    accounts
      .filter((entry) => entry.isDirectory())
      .map(async (entry): Promise<WhatsAppBackup[]> => {
        const path = join(root, entry.name, BACKUP_DIR)
        const bytes = (await listLocalCopies(path)).reduce((sum, copy) => sum + copy.bytes, 0)
        return bytes > 0 ? [{ account: entry.name, path, bytes }] : []
      })
  )
  return backups.flat()
}

// Eviction drops the downloaded bytes and keeps the file in iCloud; nothing is deleted
export async function evictWhatsAppBackup(directory: string): Promise<number> {
  const container = await realpath(expandPath(WHATSAPP_CONTAINER_DIR))
  const backup = await realpath(assertAllowed(directory))
  if (!backup.startsWith(container + '/')) throw new Error(`not a WhatsApp backup folder: ${backup}`)

  let freed = 0
  let failure: unknown
  for (const copy of await listLocalCopies(backup)) {
    try {
      await run('brctl', ['evict', copy.path], { timeoutMs: 60_000 })
      freed += copy.bytes
    } catch (err) {
      failure = err
    }
  }
  // a partial eviction still counts; reporting success when nothing was released would hide the error
  if (freed === 0 && failure) throw failure
  return freed
}
