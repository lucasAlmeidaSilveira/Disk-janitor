import { File, Folder, Loader2 } from 'lucide-react'
import { useEffect, useState } from 'react'
import type { ChildrenResult, ScanItem } from '@shared/ipc-contract'
import { InspectButtons } from './InspectButtons'
import { SizeBar } from './SizeBar'
import { formatBytes } from '@renderer/lib/format'

type State =
  | { status: 'loading' }
  | { status: 'error'; message: string }
  | ({ status: 'ready' } & ChildrenResult)

export function ItemContents({ item }: { item: ScanItem }) {
  const [state, setState] = useState<State>(() =>
    item.targets ? { status: 'ready', entries: item.targets, hiddenCount: 0 } : { status: 'loading' }
  )

  useEffect(() => {
    if (item.targets) return
    let cancelled = false
    window.janitor.listChildren(item.path).then(
      (result) => !cancelled && setState({ status: 'ready', ...result }),
      (err) =>
        !cancelled &&
        setState({ status: 'error', message: err instanceof Error ? err.message : String(err) })
    )
    return () => {
      cancelled = true
    }
  }, [item.path, item.targets])

  if (state.status === 'loading') {
    return (
      <p className="flex items-center gap-2 py-2 text-xs text-muted-foreground">
        <Loader2 className="h-3.5 w-3.5 animate-spin" /> Medindo o conteúdo…
      </p>
    )
  }

  if (state.status === 'error') {
    return <p className="py-2 text-xs text-review">Falha ao ler o conteúdo: {state.message}</p>
  }

  if (state.entries.length === 0) {
    return <p className="py-2 text-xs text-muted-foreground">Pasta vazia.</p>
  }

  const maxBytes = state.entries[0]!.bytes

  return (
    <div>
      <p className="pb-1.5 text-[11px] font-medium uppercase tracking-wide text-muted-foreground">
        {item.targets
          ? 'Só estes caminhos vão para a Lixeira — o restante da pasta é preservado'
          : 'Maiores itens dentro da pasta'}
      </p>
      <ul>
        {state.entries.map((entry) => {
          const Icon = entry.isDirectory ? Folder : File
          return (
            <li key={entry.path} className="flex items-center gap-3 py-0.5 text-xs">
              <Icon className="h-3.5 w-3.5 shrink-0 text-muted-foreground" />
              <span className="min-w-0 flex-1 truncate font-mono" title={entry.name}>
                {entry.name}
              </span>
              <div className="w-24 shrink-0">
                <SizeBar bytes={entry.bytes} maxBytes={maxBytes} muted />
              </div>
              <span className="w-20 shrink-0 text-right font-mono tabular-nums text-muted-foreground">
                {formatBytes(entry.bytes)}
              </span>
              <div className="w-[108px] shrink-0">
                <InspectButtons path={entry.path} quickLook={!entry.isDirectory} />
              </div>
            </li>
          )
        })}
      </ul>
      {state.hiddenCount > 0 && (
        <p className="pt-1.5 text-xs text-muted-foreground">
          + {state.hiddenCount} {state.hiddenCount === 1 ? 'item menor' : 'itens menores'}
        </p>
      )}
    </div>
  )
}
