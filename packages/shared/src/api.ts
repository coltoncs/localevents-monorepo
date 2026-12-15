// Fetch wrapper used by every client. Each app calls configureApi() once at
// startup to say where the API lives and how to get the signed-in user's
// token; nothing here reads environment variables or touches the DOM, so it
// runs the same in the browser, in Cloudflare Workers (SSR) and in React Native.

type TokenGetter = () => Promise<string | null>;
type Resolvable<T> = T | (() => T);

export interface ApiConfig {
	/** Origin of the Go API, e.g. "https://api.example.com". "" means same-origin. */
	baseUrl?: Resolvable<string>;
	/** Returns the current session token, or null when signed out. */
	getToken?: TokenGetter | null;
	/** Extra headers sent with every request (e.g. a client/version tag). */
	headers?: Resolvable<Record<string, string>>;
}

let baseUrl: Resolvable<string> = "";
let tokenGetter: TokenGetter | null = null;
let extraHeaders: Resolvable<Record<string, string>> = {};

function resolve<T>(value: Resolvable<T>): T {
	return typeof value === "function" ? (value as () => T)() : value;
}

export function configureApi(config: ApiConfig): void {
	if (config.baseUrl !== undefined) baseUrl = config.baseUrl;
	if (config.getToken !== undefined) tokenGetter = config.getToken;
	if (config.headers !== undefined) extraHeaders = config.headers;
}

export function setTokenGetter(getter: TokenGetter | null): void {
	tokenGetter = getter;
}

export class ApiError extends Error {
	constructor(
		public status: number,
		message: string,
	) {
		super(message);
		this.name = "ApiError";
	}
}

export function resolveUrl(path: string): string {
	if (path.startsWith("http")) return path;
	return `${resolve(baseUrl)}${path}`;
}

async function getAuthHeaders(): Promise<Record<string, string>> {
	if (!tokenGetter) return {};
	const token = await tokenGetter();
	if (!token) return {};
	return { Authorization: `Bearer ${token}` };
}

export async function apiClient<T>(
	path: string,
	options: RequestInit = {},
): Promise<T> {
	const authHeaders = await getAuthHeaders();
	const res = await fetch(resolveUrl(path), {
		...options,
		headers: {
			"Content-Type": "application/json",
			...resolve(extraHeaders),
			...authHeaders,
			...options.headers,
		},
	});

	if (!res.ok) {
		const text = await res.text().catch(() => res.statusText);
		throw new ApiError(res.status, text);
	}

	if (res.status === 204) return undefined as T;
	return res.json();
}
