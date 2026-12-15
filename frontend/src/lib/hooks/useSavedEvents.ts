import { queryKeys } from '@localevents/shared'
import {
  queryOptions,
  useMutation,
  useQuery,
  useQueryClient,
} from '@tanstack/react-query'
import {
  eventQueries,
  savedEventQueries,
  saveEvent,
  unsaveEvent,
} from '#/lib/api'

export const savedEventsOptions = queryOptions(savedEventQueries.list())

export function useSavedEvents() {
  return useQuery(savedEventsOptions)
}

export function useEventSaveCount(eventId: string) {
  return useQuery({
    ...eventQueries.saveCount(eventId),
    select: (data) => data.count,
  })
}

export function useSaveEvent() {
  const queryClient = useQueryClient()
  return useMutation({
    mutationFn: saveEvent,
    onSuccess: (_data, eventId) => {
      queryClient.invalidateQueries({ queryKey: queryKeys.savedEvents.all })
      queryClient.invalidateQueries({ queryKey: queryKeys.saveCounts.detail(eventId) })
    },
  })
}

export function useUnsaveEvent() {
  const queryClient = useQueryClient()
  return useMutation({
    mutationFn: unsaveEvent,
    onSuccess: (_data, eventId) => {
      queryClient.invalidateQueries({ queryKey: queryKeys.savedEvents.all })
      queryClient.invalidateQueries({ queryKey: queryKeys.saveCounts.detail(eventId) })
    },
  })
}
