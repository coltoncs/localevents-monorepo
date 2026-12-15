import {
	type CreateEventInput,
	type Event,
	type EventFilters,
	type MapEventFilters,
	queryKeys,
} from "@localevents/shared";
import {
	queryOptions,
	useMutation,
	useQuery,
	useQueryClient,
} from "@tanstack/react-query";
import { apiClient, eventQueries } from "#/lib/api";

export function eventListOptions(filters: EventFilters) {
	return queryOptions(eventQueries.list(filters));
}

export function mapEventListOptions(filters: MapEventFilters) {
	return queryOptions(eventQueries.map(filters));
}

export function useMapEvents(filters: MapEventFilters, enabled = true) {
	return useQuery({ ...mapEventListOptions(filters), enabled });
}

export function eventDetailOptions(id: string) {
	return queryOptions(eventQueries.detail(id));
}

export function useEvents(filters: EventFilters, enabled = true) {
	return useQuery({ ...eventListOptions(filters), enabled });
}

export function useEvent(id: string) {
	return useQuery(eventDetailOptions(id));
}

export function useMyEvents() {
	return useQuery({
		queryKey: queryKeys.user.myEvents,
		queryFn: () => apiClient<Event[]>("/api/me/events"),
	});
}

export function useCreateEvent() {
	const queryClient = useQueryClient();
	return useMutation({
		mutationFn: (data: CreateEventInput) =>
			apiClient<Event>("/api/events", {
				method: "POST",
				body: JSON.stringify(data),
			}),
		onSuccess: () => {
			queryClient.invalidateQueries({ queryKey: queryKeys.events.all });
		},
	});
}

export interface CreateSeriesInstance {
	start_time: string;
	end_time?: string;
}

export interface CreateSeriesInput {
	base: Omit<CreateEventInput, "start_time" | "end_time">;
	instances: CreateSeriesInstance[];
}

export function useCreateEventSeries() {
	const queryClient = useQueryClient();
	return useMutation({
		mutationFn: (data: CreateSeriesInput) =>
			apiClient<Event[]>("/api/events/series", {
				method: "POST",
				body: JSON.stringify(data),
			}),
		onSuccess: () => {
			queryClient.invalidateQueries({ queryKey: queryKeys.events.all });
		},
	});
}

export function useUpdateEvent() {
	const queryClient = useQueryClient();
	return useMutation({
		mutationFn: ({ id, data }: { id: string; data: CreateEventInput }) =>
			apiClient<Event>(`/api/events/${id}`, {
				method: "PUT",
				body: JSON.stringify(data),
			}),
		onSuccess: (_data, variables) => {
			queryClient.invalidateQueries({ queryKey: queryKeys.events.all });
			queryClient.invalidateQueries({
				queryKey: queryKeys.events.detail(variables.id),
			});
		},
	});
}

export function useDeleteEvent() {
	const queryClient = useQueryClient();
	return useMutation({
		mutationFn: (id: string) =>
			apiClient<void>(`/api/events/${id}`, { method: "DELETE" }),
		onSuccess: () => {
			queryClient.invalidateQueries({ queryKey: queryKeys.events.all });
		},
	});
}

export function useSeriesEvents(seriesId: string | undefined) {
	return useQuery(eventQueries.series(seriesId));
}

export function useUpdateSeries() {
	const queryClient = useQueryClient();
	return useMutation({
		mutationFn: ({
			seriesId,
			data,
		}: {
			seriesId: string;
			data: Omit<CreateEventInput, "start_time">;
		}) =>
			apiClient<Event[]>(`/api/events/series/${seriesId}`, {
				method: "PUT",
				body: JSON.stringify(data),
			}),
		onSuccess: () => {
			queryClient.invalidateQueries({ queryKey: queryKeys.events.all });
		},
	});
}
