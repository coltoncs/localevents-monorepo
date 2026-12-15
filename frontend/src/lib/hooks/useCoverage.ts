import { queryOptions, useQuery } from "@tanstack/react-query";
import { coverageQueries } from "#/lib/api";

export type { Coverage, CoverageCity } from "@localevents/shared";

// Cities we currently have events in, plus the radius the client applies around
// them. Powers the digest-signup location picker so users can only pick places
// where the weekly digest will actually have content.
export const coverageCitiesOptions = queryOptions(coverageQueries.cities());

export function useCoverageCities() {
	return useQuery(coverageCitiesOptions);
}
