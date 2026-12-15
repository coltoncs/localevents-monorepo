import { queryKeys } from '@localevents/shared'
import {
  queryOptions,
  useMutation,
  useQuery,
  useQueryClient,
} from '@tanstack/react-query'
import { updateMe, userQueries } from '#/lib/api'

export const userOptions = queryOptions(userQueries.me())

export function useUser() {
  return useQuery(userOptions)
}

export function useUpdateSettings() {
  const queryClient = useQueryClient()
  return useMutation({
    mutationFn: updateMe,
    onSuccess: (data) => {
      queryClient.setQueryData(queryKeys.user.me, data)
    },
  })
}
