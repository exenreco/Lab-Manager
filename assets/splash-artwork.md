# Desktop splash artwork

`splash-artwork.png` is original artwork generated with the built-in image generation tool. Its alpha channel is preserved. It is embedded in the Windows, macOS, and Linux desktop app by `src/splash.rs`.

The layout follows the supplied [splash reference](https://trufcreative.com/wp-content/uploads/2024/10/truf-adobe-illustrator-splash-screen-mob-thm.jpg): inline logo and title with startup information on a solid black left column, artwork on a gray right column. Both columns join at a straight seam and share rounded outer corners. The native window clears to transparent outside those corners. The real startup progress bar sits at the bottom of the left column. The generated artwork retains its alpha channel.

Progress reports completed artwork decoding, local account initialization, workspace restoration, and UI readiness. Startup runs on a worker thread. Fast starts retain the completed splash briefly for readability; time never increments the progress value. Startup failures stop progress and show an error. Closing the splash exits the application. The artwork texture is released on entering the workspace.

Run `lab-manager --splash-preview` to inspect the completed splash. This performs normal initialization, then waits for **Open workspace** instead of automatically transitioning.

Generation prompt:

> Create an original premium abstract illustration asset for the Lab Manager desktop startup splash screen. Transparent alpha background, no rectangular backdrop, no text, no lettering, no UI, no progress bar. A tall balanced sculptural composition inspired by sophisticated editorial geometric tech artwork: two interlocking translucent smoked-glass server towers, rounded server slots, flowing emerald green network ribbons, small luminous connected nodes, concentric fine-line orbital arcs, subtle black chrome and satin graphite spheres. Palette strictly emerald #49b980, deep forest, charcoal #121212, silver-gray and restrained mint highlights. Geometric graphic design meets polished 3D glass sculpture, precise clean curves, rich optical refraction, tasteful soft reflections. Front-facing with slight isometric depth. Entire artwork visible with generous transparent margins on every side, isolated, no clipped glows. Portrait 3:4 composition intended for right half of a desktop splash, elegant home lab infrastructure theme. No brand logos, no orange, no blue, no white background. Save an appropriate high quality transparent PNG asset.
