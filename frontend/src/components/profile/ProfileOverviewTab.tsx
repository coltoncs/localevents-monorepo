import { UserProfile, useUser as useClerkUser } from "@clerk/clerk-react";
import { queryKeys } from "@localevents/shared";
import { useQueryClient } from "@tanstack/react-query";
import { Link } from "@tanstack/react-router";
import { Pencil, X } from "lucide-react";
import { useState } from "react";
import { Spinner } from "#/components/Spinner";
import { useSavedEvents } from "#/lib/hooks/useSavedEvents";
import { useUser } from "#/lib/hooks/useUser";
import { useUserRole } from "#/lib/hooks/useUserRole";

function formatMonthYear(iso: string) {
	return new Date(iso).toLocaleDateString(undefined, {
		month: "long",
		year: "numeric",
	});
}

export function ProfileOverviewTab() {
	const { data: user, isLoading: userLoading } = useUser();
	const { user: clerkUser } = useClerkUser();
	const { data: saved, isLoading: savedLoading } = useSavedEvents();
	const { isUser } = useUserRole();
	const queryClient = useQueryClient();
	const [editing, setEditing] = useState(false);

	// When the user finishes editing their Clerk profile, refetch /api/me so the
	// backend's freshly re-synced username/email columns are reflected here.
	function toggleEditing() {
		setEditing((wasEditing) => {
			if (wasEditing) {
				queryClient.invalidateQueries({ queryKey: queryKeys.user.me });
			}
			return !wasEditing;
		});
	}

	if (userLoading || savedLoading) {
		return <Spinner className="py-12" />;
	}

	const recentSaved = saved?.slice(0, 3) ?? [];
	const displayName =
		clerkUser?.fullName || user?.Username || user?.Email || "Welcome";

	return (
		<div className="space-y-6">
			<div className="flex flex-wrap items-start justify-between gap-4 rounded-lg border border-(--line) bg-(--surface-strong) p-6">
				<div className="flex items-center gap-4">
					{clerkUser?.imageUrl && (
						<img
							src={clerkUser.imageUrl}
							alt={displayName}
							className="size-14 shrink-0 rounded-full object-cover"
						/>
					)}
					<div>
						<h2 className="text-lg font-semibold text-(--sea-ink)">
							{displayName}
						</h2>
						{user?.CreatedAt && (
							<p className="mt-0.5 text-sm text-(--sea-ink-soft)">
								Member since {formatMonthYear(user.CreatedAt)}
							</p>
						)}
					</div>
				</div>
				<div className="flex flex-wrap items-center gap-2">
					<button
						type="button"
						onClick={toggleEditing}
						className="inline-flex items-center gap-1.5 rounded-md border border-(--line) bg-(--surface) px-3 py-2 text-sm font-semibold text-(--sea-ink) hover:cursor-pointer hover:bg-(--link-bg-hover)"
					>
						{editing ? <X size={16} /> : <Pencil size={16} />}
						{editing ? "Close" : "Edit profile"}
					</button>
					{isUser && (
						<Link
							to="/apply-author"
							className="inline-flex items-center rounded-md border border-(--line) bg-(--surface) px-3 py-2 text-sm font-semibold text-(--sea-ink) no-underline hover:bg-(--surface-strong)"
						>
							Apply to be Author
						</Link>
					)}
				</div>
			</div>

			{editing && (
				<div className="overflow-x-auto rounded-lg bg-none flex justify-center pt-8 pb-12">
					<UserProfile
						routing="virtual"
						appearance={{
							elements: {
								rootBox: "w-full",
								cardBox: "w-full max-w-none shadow-none border-none",
								card: "bg-transparent shadow-none",
								navbar: "bg-transparent",
								scrollBox: "bg-transparent",
							},
						}}
					/>
				</div>
			)}

			<section>
				<div className="mb-3 flex items-center justify-between">
					<h3 className="text-sm font-semibold text-(--sea-ink)">
						Recent saves
						{saved && saved.length > 0 && (
							<span className="ml-2 font-normal text-(--sea-ink-soft)">
								{saved.length.toLocaleString()} saved
							</span>
						)}
					</h3>
					{recentSaved.length > 0 && (
						<Link
							to="/profile"
							search={{ tab: "saved" }}
							className="text-xs font-medium text-(--lagoon-deep) no-underline hover:text-(--lagoon)"
						>
							View all
						</Link>
					)}
				</div>
				{recentSaved.length === 0 ? (
					<EmptyPanel>
						Nothing saved yet.{" "}
						<Link
							to="/events"
							className="font-medium text-(--lagoon-deep) no-underline"
						>
							Browse events
						</Link>
						.
					</EmptyPanel>
				) : (
					<ul className="space-y-2">
						{recentSaved.map((event) => (
							<li key={event.ID}>
								<Link
									to="/events/$eventId"
									params={{ eventId: event.ID }}
									className="flex items-center justify-between rounded-lg border border-(--line) bg-(--surface-strong) px-3 py-2 no-underline hover:bg-(--surface)"
								>
									<span className="truncate text-sm text-(--sea-ink)">
										{event.Title}
									</span>
									<span className="shrink-0 pl-3 text-xs text-(--sea-ink-soft)">
										{new Date(event.StartTime).toLocaleDateString(undefined, {
											month: "short",
											day: "numeric",
										})}
									</span>
								</Link>
							</li>
						))}
					</ul>
				)}
			</section>
		</div>
	);
}

function EmptyPanel({ children }: { children: React.ReactNode }) {
	return (
		<div className="rounded-lg border border-dashed border-(--line) px-4 py-8 text-center text-sm text-(--sea-ink-soft)">
			{children}
		</div>
	);
}
