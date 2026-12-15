import { type AdminStats, queryKeys } from "@localevents/shared";
import { useQuery } from "@tanstack/react-query";
import { apiClient } from "#/lib/api";

export function useAdminStats() {
	return useQuery({
		queryKey: queryKeys.admin.stats,
		queryFn: () => apiClient<AdminStats>("/api/admin/stats"),
		refetchInterval: 60_000,
	});
}
