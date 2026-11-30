import { create } from 'zustand'

type SelectionState = {
  selection: Record<string, Set<string>>
  toggle: (categoryId: string, itemId: string) => void
  setMany: (categoryId: string, itemIds: string[], selected: boolean) => void
  clear: (categoryId: string) => void
}

export const useSelectionStore = create<SelectionState>((set, get) => ({
  selection: {},

  toggle: (categoryId, itemId) => {
    const current = new Set(get().selection[categoryId] ?? [])
    if (current.has(itemId)) current.delete(itemId)
    else current.add(itemId)
    set({ selection: { ...get().selection, [categoryId]: current } })
  },

  setMany: (categoryId, itemIds, selected) => {
    const current = new Set(get().selection[categoryId] ?? [])
    for (const id of itemIds) {
      if (selected) current.add(id)
      else current.delete(id)
    }
    set({ selection: { ...get().selection, [categoryId]: current } })
  },

  clear: (categoryId) => {
    const next = { ...get().selection }
    delete next[categoryId]
    set({ selection: next })
  },
}))
