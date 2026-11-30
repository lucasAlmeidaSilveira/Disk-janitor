import { Eye, FolderSearch } from 'lucide-react'
import { toast } from 'sonner'
import { Button } from './ui/button'

type InspectButtonsProps = {
  path: string
  quickLook: boolean
}

const report = (err: unknown) =>
  toast.error('Não foi possível abrir', {
    description: err instanceof Error ? err.message : String(err),
  })

export function InspectButtons({ path, quickLook }: InspectButtonsProps) {
  return (
    <div className="flex items-center justify-end gap-0.5">
      {quickLook && (
        <Button
          variant="ghost"
          size="icon"
          className="h-7 w-7 text-muted-foreground"
          title="Pré-visualizar (Quick Look)"
          aria-label="Pré-visualizar"
          onClick={() => window.janitor.quickLookItem(path).catch(report)}
        >
          <Eye className="h-3.5 w-3.5" />
        </Button>
      )}
      <Button
        variant="ghost"
        size="icon"
        className="h-7 w-7 text-muted-foreground"
        title="Mostrar no Finder"
        aria-label="Mostrar no Finder"
        onClick={() => window.janitor.revealItem(path).catch(report)}
      >
        <FolderSearch className="h-3.5 w-3.5" />
      </Button>
    </div>
  )
}
