import { AlertTriangle, CircleDot } from 'lucide-react'
import type { ScanItem } from '@shared/ipc-contract'
import { Badge } from './ui/badge'
import { isRecentlyActive } from '@renderer/lib/activity'

export function UsageBadge({ item }: { item: ScanItem }) {
  if (item.runningApp) {
    return (
      <Badge
        variant="review"
        className="max-w-[14rem] shrink-0"
        title={`${item.runningApp} está com arquivos abertos aqui. Feche antes de limpar.`}
      >
        <CircleDot className="h-3 w-3 shrink-0" strokeWidth={2.5} />
        <span className="truncate">Aberto: {item.runningApp}</span>
      </Badge>
    )
  }

  if (isRecentlyActive(item)) {
    return (
      <Badge
        variant="caution"
        className="shrink-0"
        title="Usado ou modificado nos últimos 7 dias — pode ainda estar em uso"
      >
        <AlertTriangle className="h-3 w-3" strokeWidth={2.5} />
        Em uso?
      </Badge>
    )
  }

  return null
}
