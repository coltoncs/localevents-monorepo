import { queryKeys } from '@localevents/shared'
import {
  queryOptions,
  useMutation,
  useQuery,
  useQueryClient,
} from '@tanstack/react-query'
import {
  apiClient,
  notificationQueries,
  updateNotificationPreferences,
} from '#/lib/api'

export const notificationPreferencesOptions = queryOptions(
  notificationQueries.preferences(),
)

export function useNotificationPreferences() {
  return useQuery(notificationPreferencesOptions)
}

export function useUpdateNotificationPreferences() {
  const queryClient = useQueryClient()
  return useMutation({
    mutationFn: updateNotificationPreferences,
    onSuccess: (data) => {
      queryClient.setQueryData(queryKeys.notifications.preferences, data)
    },
  })
}

export function useTriggerDigest() {
  return useMutation({
    mutationFn: () =>
      apiClient<{ status: string }>('/api/me/notifications/trigger-digest', {
        method: 'POST',
      }),
  })
}
