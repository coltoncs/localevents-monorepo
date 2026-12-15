import AsyncStorage from "@react-native-async-storage/async-storage";
import { createAsyncStoragePersister } from "@tanstack/query-async-storage-persister";
import { QueryClient } from "@tanstack/react-query";
import { ApiError } from "@/lib/api";

const DAY = 24 * 60 * 60 * 1000;

export const queryClient = new QueryClient({
	defaultOptions: {
		queries: {
			staleTime: 60 * 1000,
			// Keep data around long enough for the persisted cache to be useful offline.
			gcTime: DAY,
			retry: (failureCount, error) => {
				// Auth and not-found errors won't fix themselves on retry.
				if (error instanceof ApiError && error.status < 500) return false;
				return failureCount < 2;
			},
		},
	},
});

export const queryPersister = createAsyncStoragePersister({
	storage: AsyncStorage,
	key: "919events-query-cache",
});

export const PERSIST_MAX_AGE = DAY;

/**
 * Bump when a cached response shape changes in a way old data would break.
 * The persisted cache is dropped when this differs from the stored value.
 */
export const PERSIST_BUSTER = "1";
