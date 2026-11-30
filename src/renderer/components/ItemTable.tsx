import { AlertTriangle, ArrowDown, ArrowUp, ChevronDown, ChevronRight, Search } from 'lucide-react'
import { useMemo, useState, type MouseEvent } from 'react'
import type { ScanItem, ScanResult } from '@shared/ipc-contract'
import { Badge } from './ui/badge'
import { Button } from './ui/button'
import { Checkbox } from './ui/checkbox'
import { InspectButtons } from './InspectButtons'
import { ItemContents } from './ItemContents'
import { PathText } from './PathText'
import { SizeBar } from './SizeBar'
import { isRecentlyActive, lastActivity } from '@renderer/lib/activity'
import { formatAge, formatBytes, formatDate } from '@renderer/lib/format'
import { cn } from '@renderer/lib/utils'

type SortKey = 'size' | 'activity' | 'name'
type Sort = { key: SortKey; ascending: boolean }

const DEFAULT_ASCENDING: Record<SortKey, boolean> = { size: false, activity: true, name: true }
const SEARCH_THRESHOLD = 8

const sortItems = (items: ScanItem[], sort: Sort): ScanItem[] => {
  const direction = sort.ascending ? 1 : -1
  return [...items].sort((a, b) => {
    if (sort.key === 'name') return direction * a.label.localeCompare(b.label, 'pt-BR')
    if (sort.key === 'size') return direction * (a.bytes - b.bytes)
    const timeA = lastActivity(a)
    const timeB = lastActivity(b)
    if (timeA === null || timeB === null) return timeA === timeB ? 0 : timeA === null ? 1 : -1
    return direction * (timeA - timeB)
  })
}

type Section = {
  key: string
  title: string
  items: ScanItem[]
  bytes: number
}

const toSections = (items: ScanItem[], sort: Sort): Section[] => {
  const byKey = new Map<string, Section>()
  for (const item of items) {
    const key = item.group ? `group:${item.group}` : item.id
    const section = byKey.get(key) ?? { key, title: item.label, items: [], bytes: 0 }
    section.items.push(item)
    section.bytes += item.bytes
    if (item.label.length < section.title.length) section.title = item.label
    byKey.set(key, section)
  }
  const sections = [...byKey.values()]
  if (sort.key === 'size') {
    sections.sort((a, b) => (sort.ascending ? 1 : -1) * (a.bytes - b.bytes))
  }
  return sections
}

const matches = (item: ScanItem, needle: string): boolean =>
  [item.label, item.path, item.note].some((text) => text?.toLowerCase().includes(needle))

const stopRowToggle = (event: MouseEvent) => event.stopPropagation()

type ItemTableProps = {
  scan: ScanResult
  selected: ReadonlySet<string>
  onToggle: (id: string) => void
  onSetMany: (ids: string[], selected: boolean) => void
}

export function ItemTable({ scan, selected, onToggle, onSetMany }: ItemTableProps) {
  const [query, setQuery] = useState('')
  const [sort, setSort] = useState<Sort>({ key: 'size', ascending: false })
  const [expandedIds, setExpandedIds] = useState<ReadonlySet<string>>(new Set())

  const needle = query.trim().toLowerCase()
  const sections = useMemo(() => {
    const filtered = needle ? scan.items.filter((item) => matches(item, needle)) : scan.items
    return toSections(sortItems(filtered, sort), sort)
  }, [scan.items, needle, sort])

  const visible = sections.flatMap((section) => section.items)
  const visibleCleanableIds = visible.filter((item) => item.cleanable).map((item) => item.id)
  const selectedVisibleCount = visibleCleanableIds.filter((id) => selected.has(id)).length
  const allSelected = visibleCleanableIds.length > 0 && selectedVisibleCount === visibleCleanableIds.length
  const maxBytes = Math.max(0, ...visible.map((item) => item.bytes))
  const showActivity = scan.items.some((item) => lastActivity(item) !== null)
  const columnCount = showActivity ? 5 : 4

  const sortBy = (key: SortKey) =>
    setSort((previous) =>
      previous.key === key
        ? { key, ascending: !previous.ascending }
        : { key, ascending: DEFAULT_ASCENDING[key] }
    )

  const toggleExpanded = (id: string) =>
    setExpandedIds((previous) => {
      const next = new Set(previous)
      if (next.has(id)) next.delete(id)
      else next.add(id)
      return next
    })

  return (
    <div className="space-y-3">
      {scan.items.length > SEARCH_THRESHOLD && (
        <div className="flex items-center justify-between gap-4">
          <label className="relative block w-72">
            <Search className="pointer-events-none absolute left-3 top-1/2 h-3.5 w-3.5 -translate-y-1/2 text-muted-foreground" />
            <input
              type="search"
              value={query}
              onChange={(event) => setQuery(event.target.value)}
              placeholder="Filtrar por nome ou caminho"
              aria-label="Filtrar itens"
              className="h-8 w-full rounded-md border border-border/70 bg-card/60 pl-9 pr-3 text-sm outline-none placeholder:text-muted-foreground focus-visible:ring-2 focus-visible:ring-ring"
            />
          </label>
          <p className="text-xs text-muted-foreground">
            {needle
              ? `${visible.length} de ${scan.items.length} itens`
              : `${scan.items.length} itens`}
          </p>
        </div>
      )}

      <div className="overflow-hidden rounded-xl border border-border/60 bg-card/60">
        <table className="w-full table-fixed text-sm">
          <thead className="border-b border-border/60 text-xs text-muted-foreground">
            <tr>
              <th className="w-12 px-4 py-3 text-left font-medium">
                <Checkbox
                  aria-label="Selecionar todos os itens visíveis"
                  checked={allSelected ? true : selectedVisibleCount > 0 ? 'indeterminate' : false}
                  onCheckedChange={() => onSetMany(visibleCleanableIds, !allSelected)}
                  disabled={visibleCleanableIds.length === 0}
                />
              </th>
              <SortableHeader label="Item" sortKey="name" sort={sort} onSort={sortBy} />
              {showActivity && (
                <SortableHeader
                  label="Atividade"
                  sortKey="activity"
                  sort={sort}
                  onSort={sortBy}
                  className="w-48"
                />
              )}
              <SortableHeader
                label="Tamanho"
                sortKey="size"
                sort={sort}
                onSort={sortBy}
                className="w-32"
                alignRight
              />
              <th className="w-28 px-2 py-3" aria-label="Ações" />
            </tr>
          </thead>

          {sections.length === 0 && (
            <tbody>
              <tr>
                <td colSpan={columnCount} className="px-4 py-8 text-center text-muted-foreground">
                  Nenhum item corresponde a “{query.trim()}”.
                </td>
              </tr>
            </tbody>
          )}

          {sections.map((section) => {
            const grouped = section.items.length > 1
            const groupIds = section.items.filter((item) => item.cleanable).map((item) => item.id)
            const groupSelectedCount = groupIds.filter((id) => selected.has(id)).length
            const groupAllSelected = groupIds.length > 0 && groupSelectedCount === groupIds.length

            return (
              <tbody key={section.key} className="border-b border-border/40 last:border-0">
                {grouped && (
                  <tr className="bg-muted/30">
                    <td className="px-4 py-2">
                      <Checkbox
                        aria-label={`Selecionar tudo de ${section.title}`}
                        checked={
                          groupAllSelected ? true : groupSelectedCount > 0 ? 'indeterminate' : false
                        }
                        onCheckedChange={() => onSetMany(groupIds, !groupAllSelected)}
                        disabled={groupIds.length === 0}
                      />
                    </td>
                    <td className="px-4 py-2" colSpan={showActivity ? 2 : 1}>
                      <div className="flex items-baseline gap-2">
                        <span className="truncate font-medium" title={section.title}>
                          {section.title}
                        </span>
                        <span className="shrink-0 text-xs text-muted-foreground">
                          {section.items.length} itens
                        </span>
                      </div>
                    </td>
                    <td className="whitespace-nowrap px-4 py-2 text-right font-mono font-medium tabular-nums">
                      {formatBytes(section.bytes)}
                    </td>
                    <td />
                  </tr>
                )}

                {section.items.map((item) => {
                  const checked = item.cleanable && selected.has(item.id)
                  const expandable = item.kind === 'directory' || Boolean(item.targets)
                  const expanded = expandedIds.has(item.id)
                  const ExpandIcon = expanded ? ChevronDown : ChevronRight

                  return [
                    <tr
                      key={item.id}
                      onClick={() => item.cleanable && onToggle(item.id)}
                      className={cn(
                        'border-t border-border/40 transition-colors first:border-t-0',
                        item.cleanable ? 'cursor-pointer hover:bg-muted/20' : 'text-muted-foreground',
                        checked && 'bg-primary/5'
                      )}
                    >
                      <td className="px-4 py-3 align-top" onClick={stopRowToggle}>
                        <Checkbox
                          aria-label={`Selecionar ${item.label}`}
                          checked={checked}
                          onCheckedChange={() => onToggle(item.id)}
                          disabled={!item.cleanable}
                        />
                      </td>
                      <td className={cn('px-4 py-3', grouped && 'pl-8')}>
                        <div className="flex items-center gap-2">
                          <span className="truncate font-medium" title={item.label}>
                            {item.label}
                          </span>
                          {isRecentlyActive(item) && (
                            <Badge
                              variant="caution"
                              className="shrink-0"
                              title="Usado ou modificado nos últimos 7 dias — pode ainda estar em uso"
                            >
                              <AlertTriangle className="h-3 w-3" strokeWidth={2.5} />
                              Em uso?
                            </Badge>
                          )}
                          {!item.cleanable && (
                            <Badge variant="outline" className="shrink-0 text-muted-foreground">
                              Só informativo
                            </Badge>
                          )}
                        </div>
                        {item.note && (
                          <p className="mt-0.5 text-xs text-muted-foreground">{item.note}</p>
                        )}
                        {item.kind === 'command' ? (
                          <code className="mt-0.5 block truncate font-mono text-xs text-muted-foreground">
                            $ {item.path}
                          </code>
                        ) : (
                          <PathText
                            path={item.path}
                            hideName={item.path.endsWith('/' + item.label)}
                            className="mt-0.5"
                          />
                        )}
                      </td>
                      {showActivity && (
                        <td className="whitespace-nowrap px-4 py-3 align-top text-xs">
                          <Activity item={item} />
                        </td>
                      )}
                      <td className="px-4 py-3 align-top">
                        <p className="whitespace-nowrap text-right font-mono font-medium tabular-nums">
                          {formatBytes(item.bytes)}
                        </p>
                        <div className="mt-1.5">
                          <SizeBar bytes={item.bytes} maxBytes={maxBytes} muted={!item.cleanable} />
                        </div>
                      </td>
                      <td className="px-2 py-2 align-top" onClick={stopRowToggle}>
                        <div className="flex items-center justify-end gap-0.5">
                          {expandable && (
                            <Button
                              variant="ghost"
                              size="icon"
                              className="h-7 w-7 text-muted-foreground"
                              title={expanded ? 'Ocultar conteúdo' : 'Ver o que tem dentro'}
                              aria-label={expanded ? 'Ocultar conteúdo' : 'Ver o que tem dentro'}
                              aria-expanded={expanded}
                              onClick={() => toggleExpanded(item.id)}
                            >
                              <ExpandIcon className="h-3.5 w-3.5" />
                            </Button>
                          )}
                          {item.kind !== 'command' && (
                            <InspectButtons path={item.path} quickLook={item.kind === 'file'} />
                          )}
                        </div>
                      </td>
                    </tr>,
                    expanded && (
                      <tr key={`${item.id}:contents`} className="bg-background/40">
                        <td />
                        <td colSpan={columnCount - 1} className={cn('pb-3 pl-4 pr-2 pt-1', grouped && 'pl-8')}>
                          <ItemContents item={item} />
                        </td>
                      </tr>
                    ),
                  ]
                })}
              </tbody>
            )
          })}

          <tfoot className="border-t border-border/60 bg-muted/30">
            <tr>
              <td colSpan={columnCount - 2} className="px-4 py-3 text-sm text-muted-foreground">
                Total removível · escaneado {formatDate(scan.scannedAt)}
              </td>
              <td className="whitespace-nowrap px-4 py-3 text-right font-mono text-base font-semibold tabular-nums">
                {formatBytes(scan.totalBytes)}
              </td>
              <td />
            </tr>
          </tfoot>
        </table>
      </div>

      {scan.hiddenCount > 0 && (
        <p className="text-xs text-muted-foreground">
          Mostrando só os {scan.items.length} maiores. Outros {scan.hiddenCount}{' '}
          {scan.hiddenCount === 1 ? 'item ficou' : 'itens ficaram'} de fora — eles aparecem conforme
          você limpa e reescaneia.
        </p>
      )}
    </div>
  )
}

type SortableHeaderProps = {
  label: string
  sortKey: SortKey
  sort: Sort
  onSort: (key: SortKey) => void
  className?: string
  alignRight?: boolean
}

function SortableHeader({ label, sortKey, sort, onSort, className, alignRight }: SortableHeaderProps) {
  const active = sort.key === sortKey
  const Arrow = sort.ascending ? ArrowUp : ArrowDown

  return (
    <th
      className={cn('px-4 py-3 font-medium', alignRight ? 'text-right' : 'text-left', className)}
      aria-sort={active ? (sort.ascending ? 'ascending' : 'descending') : 'none'}
    >
      <button
        type="button"
        onClick={() => onSort(sortKey)}
        title={`Ordenar por ${label.toLowerCase()}`}
        className={cn(
          'inline-flex items-center gap-1 rounded uppercase tracking-wide transition-colors hover:text-foreground focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring',
          active && 'text-foreground'
        )}
      >
        {label}
        {active && <Arrow className="h-3 w-3" />}
      </button>
    </th>
  )
}

function Activity({ item }: { item: ScanItem }) {
  if (!item.lastUsed && !item.lastModified) {
    return <span className="text-muted-foreground">—</span>
  }
  return (
    <>
      {item.lastUsed && (
        <p title={formatDate(item.lastUsed)}>usado {formatAge(item.lastUsed)}</p>
      )}
      {item.lastModified && (
        <p
          title={formatDate(item.lastModified)}
          className={cn(item.lastUsed && 'text-muted-foreground')}
        >
          modificado {formatAge(item.lastModified)}
        </p>
      )}
    </>
  )
}
