import { queryKeys, type RecommendationsArgs } from "@localevents/shared";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { recommendationQueries, recordEventView } from "#/lib/api";

export type {
	RecommendationsArgs as UseRecommendationsArgs,
	RecommendationsResponse,
} from "@localevents/shared";

export function useRecommendations(args: RecommendationsArgs) {
	return useQuery(recommendationQueries.list(args));
}

// Recording a card impression. Fire-and-forget — failure doesn't matter.
export function useRecordEventView() {
	const queryClient = useQueryClient();
	return useMutation({
		mutationFn: recordEventView,
		onSuccess: () => {
			// View counts toward signal — invalidate so cold-start state can flip.
			// Only mark stale: impressions fire while the carousel drifts, and
			// refetching would re-rank and rebuild the row under the visitor.
			// Fresh rankings load the next time the section mounts.
			queryClient.invalidateQueries({
				queryKey: queryKeys.recommendations.all,
				refetchType: "none",
			});
		},
	});
}
