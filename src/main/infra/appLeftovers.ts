import { access, readdir, stat } from 'node:fs/promises'
import { homedir } from 'node:os'
import { isAbsolute, join } from 'node:path'
import type { ScanItem } from '@shared/ipc-contract'
import { measurePath } from './du'
import { listInstalledApps, type InstalledApp } from './installedApps'
import { plistFirstArrayString, plistString, readPlistAsXml } from './plist'

type LocationMode = 'bundle' | 'mixed' | 'group' | 'launch-agent'

type Location = {
  dir: string
  label: string
  mode: LocationMode
  stripSuffixes?: readonly string[]
  // Tiny files that installed apps of the same vendor may still read (e.g. shared Office prefs)
  vendorOwned?: boolean
}

const LOCATIONS: readonly Location[] = [
  { dir: 'Application Support', label: 'Application Support', mode: 'mixed' },
  { dir: 'Caches', label: 'Cache', mode: 'bundle' },
  { dir: 'Containers', label: 'Container (dados do app)', mode: 'bundle' },
  { dir: 'Group Containers', label: 'Group Container', mode: 'group' },
  {
    dir: 'Preferences',
    label: 'Preferências',
    mode: 'bundle',
    stripSuffixes: ['.plist'],
    vendorOwned: true,
  },
  {
    dir: 'Saved Application State',
    label: 'Estado salvo de janelas',
    mode: 'bundle',
    stripSuffixes: ['.savedState'],
  },
  { dir: 'HTTPStorages', label: 'HTTP storage', mode: 'bundle', stripSuffixes: ['.binarycookies'] },
  { dir: 'WebKit', label: 'WebKit storage', mode: 'bundle' },
  { dir: 'Cookies', label: 'Cookies', mode: 'bundle', stripSuffixes: ['.binarycookies'] },
  { dir: 'LaunchAgents', label: 'Launch Agent', mode: 'launch-agent', stripSuffixes: ['.plist'] },
]

const BUNDLE_ID_RE = /^[a-z0-9-]+(\.[a-z0-9_-]+)+$/i
const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i
const TEAM_ID_RE = /^([A-Z0-9]{10})\.(.+)$/
const APPLE_NAMESPACE_RE = /^([a-z]+\.)?(com\.apple\.|is\.workflow\.|tvappservices\b)/i

// macOS-owned or user-data folders in Application Support that never belong to a removable app
const PROTECTED_NAMES = new Set([
  'addressbook',
  'animoji',
  'appplaceholdersyncd',
  'appstore',
  'apple',
  'askpermission',
  'askpermissiond',
  'automator',
  'byhost',
  'caches',
  'callhistorydb',
  'callhistorytransactions',
  'cef',
  'clouddocs',
  'contactsd',
  'controlcenter',
  'crashreporter',
  'differentialprivacy',
  'diskimages',
  'dock',
  'facetime',
  'familycircled',
  'fileprovider',
  'homeenergyd',
  'icdd',
  'icloud',
  'identityservicesd',
  'knowledge',
  'locationaccessstored',
  'mail',
  'mbuseragent',
  'messages',
  'mobilesync',
  'music',
  'networkserviceproxy',
  'notes',
  'photos',
  'safari',
  'sesstorage',
  'softwareupdate',
  'spotlight',
  'stickersd',
  'syncservices',
  'tipsd',
])

const MIN_NAME_PREFIX_LENGTH = 5

type OwnershipIndex = {
  bundleIds: string[]
  names: Set<string>
  vendors: Set<string>
}

const normalizeName = (value: string): string => value.toLowerCase().replace(/[^a-z0-9]/g, '')

const vendorOf = (bundleId: string): string | null => {
  const segments = bundleId.toLowerCase().split('.')
  return segments.length >= 3 ? normalizeName(segments[1]!) : null
}

const buildIndex = (apps: InstalledApp[]): OwnershipIndex => {
  const index: OwnershipIndex = { bundleIds: [], names: new Set(), vendors: new Set() }
  for (const app of apps) {
    if (app.bundleId) {
      index.bundleIds.push(app.bundleId.toLowerCase())
      const vendor = vendorOf(app.bundleId)
      if (vendor) index.vendors.add(vendor)
    }
    for (const name of app.names) {
      const normalized = normalizeName(name)
      if (normalized) index.names.add(normalized)
    }
  }
  return index
}

const isBundleOwned = (key: string, index: OwnershipIndex): boolean => {
  const lower = key.toLowerCase()
  return index.bundleIds.some(
    (id) => lower === id || lower.startsWith(id + '.') || id.startsWith(lower + '.')
  )
}

const isNameOwned = (key: string, index: OwnershipIndex): boolean => {
  const normalized = normalizeName(key)
  if (!normalized || index.vendors.has(normalized)) return true
  for (const name of index.names) {
    if (normalized === name) return true
    if (name.length >= MIN_NAME_PREFIX_LENGTH && normalized.startsWith(name)) return true
  }
  return false
}

const stripSuffixes = (name: string, suffixes: readonly string[] = []): string => {
  for (const suffix of suffixes) {
    if (name.endsWith(suffix)) return name.slice(0, -suffix.length)
  }
  return name
}

const isIgnoredKey = (key: string): boolean =>
  key.startsWith('.') || APPLE_NAMESPACE_RE.test(key) || UUID_RE.test(key)

const isVendorOwned = (key: string, index: OwnershipIndex): boolean => {
  const vendor = vendorOf(key)
  return vendor !== null && index.vendors.has(vendor)
}

type Candidate = {
  key: string
  path: string
  location: Location
}

const listEntries = async (dir: string): Promise<string[]> =>
  (await readdir(dir).catch(() => [])).filter((name) => !name.startsWith('.'))

async function findBundleOrphans(
  location: Location,
  dir: string,
  index: OwnershipIndex
): Promise<Candidate[]> {
  const found: Candidate[] = []
  for (const entry of await listEntries(dir)) {
    const key = stripSuffixes(entry, location.stripSuffixes)
    if (isIgnoredKey(key) || !BUNDLE_ID_RE.test(key)) continue
    if (isBundleOwned(key, index)) continue
    if (location.vendorOwned && isVendorOwned(key, index)) continue
    found.push({ key, path: join(dir, entry), location })
  }
  return found
}

async function findMixedOrphans(
  location: Location,
  dir: string,
  index: OwnershipIndex
): Promise<Candidate[]> {
  const found: Candidate[] = []
  for (const entry of await listEntries(dir)) {
    const key = stripSuffixes(entry, location.stripSuffixes)
    if (isIgnoredKey(key) || PROTECTED_NAMES.has(normalizeName(key))) continue
    const owned = BUNDLE_ID_RE.test(key) ? isBundleOwned(key, index) : isNameOwned(key, index)
    if (owned) continue
    found.push({ key, path: join(dir, entry), location })
  }
  return found
}

// Group containers are shared by every app of the same Team ID, so one live sibling keeps them all
async function findGroupOrphans(
  location: Location,
  dir: string,
  index: OwnershipIndex
): Promise<Candidate[]> {
  const parsed = (await listEntries(dir)).map((entry) => {
    const teamMatch = entry.match(TEAM_ID_RE)
    const rest = (teamMatch ? teamMatch[2]! : entry).replace(/^group\./, '')
    return { entry, teamId: teamMatch?.[1] ?? null, rest }
  })

  const isOwned = ({ rest }: { rest: string }) =>
    isBundleOwned(rest, index) || isVendorOwned(rest, index)

  const aliveTeams = new Set(
    parsed.filter((p) => p.teamId && isOwned(p)).map((p) => p.teamId as string)
  )

  return parsed
    .filter(({ rest }) => !isIgnoredKey(rest) && BUNDLE_ID_RE.test(rest))
    .filter((p) => !isOwned(p) && !(p.teamId && aliveTeams.has(p.teamId)))
    .map(({ entry }) => ({ key: entry, path: join(dir, entry), location }))
}

const launchAgentProgramExists = async (plistPath: string): Promise<boolean> => {
  const xml = await readPlistAsXml(plistPath)
  if (!xml) return true
  const program = plistString(xml, 'Program') ?? plistFirstArrayString(xml, 'ProgramArguments')
  if (!program || !isAbsolute(program)) return true
  return access(program).then(
    () => true,
    () => false
  )
}

async function findLaunchAgentOrphans(location: Location, dir: string): Promise<Candidate[]> {
  const found: Candidate[] = []
  for (const entry of await listEntries(dir)) {
    if (!entry.endsWith('.plist')) continue
    const key = stripSuffixes(entry, location.stripSuffixes)
    if (isIgnoredKey(key)) continue
    const path = join(dir, entry)
    if (await launchAgentProgramExists(path)) continue
    found.push({ key, path, location })
  }
  return found
}

const findOrphans = (location: Location, library: string, index: OwnershipIndex) => {
  const dir = join(library, location.dir)
  switch (location.mode) {
    case 'bundle':
      return findBundleOrphans(location, dir, index)
    case 'mixed':
      return findMixedOrphans(location, dir, index)
    case 'group':
      return findGroupOrphans(location, dir, index)
    case 'launch-agent':
      return findLaunchAgentOrphans(location, dir)
  }
}

// Extensions and helpers (com.vendor.App.Widget) belong with their app (com.vendor.App).
// Group containers carry a Team ID and a "group." prefix that the app's other leftovers don't.
const appKeyOf = (key: string): string => {
  const bare = key.replace(TEAM_ID_RE, '$2').replace(/^group\./, '')
  const [, vendor, app] = BUNDLE_ID_RE.test(bare) ? bare.toLowerCase().split('.') : []
  return vendor && app ? `${vendor}.${app}` : normalizeName(bare)
}

// A folder named after the app ("REAPER") joins the bundle-id group of that app ("cockos.reaper")
const joinNamedFoldersToBundles = (items: ScanItem[]): void => {
  const bundleGroupsByApp = new Map<string, Set<string>>()
  for (const { group } of items) {
    const app = group!.split('.')[1]
    if (!app) continue
    bundleGroupsByApp.set(app, (bundleGroupsByApp.get(app) ?? new Set()).add(group!))
  }
  for (const item of items) {
    const candidates = bundleGroupsByApp.get(item.group!)
    if (candidates?.size === 1) item.group = [...candidates][0]!
  }
}

async function toScanItem(candidate: Candidate): Promise<ScanItem | null> {
  const [size, stats] = await Promise.all([
    measurePath(candidate.path),
    stat(candidate.path).catch(() => null),
  ])
  if (!size.exists) return null
  return {
    id: `leftover:${candidate.path}`,
    label: candidate.key,
    path: candidate.path,
    kind: stats?.isDirectory() ? 'directory' : 'file',
    bytes: size.bytes,
    ...(stats ? { lastModified: stats.mtime.toISOString() } : {}),
    group: appKeyOf(candidate.key),
    cleanable: true,
    note: candidate.location.label,
  }
}

// Keep every leftover of the same app adjacent; heaviest apps first
const sortGroupedByApp = (items: ScanItem[]): ScanItem[] => {
  const groupBytes = new Map<string, number>()
  for (const item of items) {
    groupBytes.set(item.group!, (groupBytes.get(item.group!) ?? 0) + item.bytes)
  }
  return items.sort((a, b) => {
    const ga = a.group!
    const gb = b.group!
    if (ga !== gb) {
      const diff = groupBytes.get(gb)! - groupBytes.get(ga)!
      return diff !== 0 ? diff : ga.localeCompare(gb)
    }
    return b.bytes - a.bytes
  })
}

export async function scanAppLeftovers(): Promise<ScanItem[]> {
  const index = buildIndex(await listInstalledApps())
  const library = join(homedir(), 'Library')

  const candidates = (
    await Promise.all(LOCATIONS.map((location) => findOrphans(location, library, index)))
  ).flat()

  const items = (await Promise.all(candidates.map(toScanItem))).filter(
    (item): item is ScanItem => item !== null
  )
  joinNamedFoldersToBundles(items)
  return sortGroupedByApp(items)
}
