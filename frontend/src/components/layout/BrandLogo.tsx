// The 919events lockup. Both theme variants are rendered and toggled with the
// `dark:` variant: the theme init script in __root.tsx sets `.dark` on <html>
// before first paint, so only one ever shows and there's no flash.
//
// `className` sets the height (e.g. "h-6 sm:h-7"); width follows the aspect ratio.
export function BrandLogo({ className = "h-6" }: { className?: string }) {
	return (
		<>
			<img
				src="/brand/919events-lockup-light.svg"
				alt=""
				width={141}
				height={25}
				className={`block w-auto dark:hidden ${className}`}
			/>
			<img
				src="/brand/919events-lockup-dark.svg"
				alt=""
				width={141}
				height={25}
				className={`hidden w-auto dark:block ${className}`}
			/>
		</>
	);
}
