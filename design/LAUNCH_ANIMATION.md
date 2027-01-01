# Launch animation: build spec

Build this natively in SwiftUI. Do not embed a video. `yard-by-yard-launch-screen.png` shows the finished frame.

## Behavior

- Show it once on a cold launch, as an overlay above the app's normal first screen. Then fade it out over 0.25 s.
- Let the app load underneath. Do not delay loading, saving or reminders.
- Skip it when a race is in progress, so nobody waits during a race. A tap also skips it.
- With Reduce Motion on, show the finished frame for 0.6 s with no movement.
- Give it one accessibility label, "Yard by Yard", and hide the shapes from VoiceOver.

## System launch screen

iOS does not animate the system launch screen. Make it plain daytime cream `#FFFAF3` (the `LaunchBackground` color asset) with no text or image, so it blends into the first frame. The animation itself uses the sky colors for the time the app opens. The project currently generates its launch screen (`INFOPLIST_KEY_UILaunchScreen_Generation`). Set the background with a color asset.

## Colors

| Part | Color |
| :- | :- |
| Background | `#B757EB` |
| Ring | `#F2F2F7` at 83% opacity |
| Dot, drop, apple, text | `#FFFFFF` |

## Layout (402 x 874 pt reference screen)

- Logo: 184 x 184 pt, centered horizontally, its center 348.5 pt from the top.
- Name: "Yard by Yard", Barlow Condensed Bold 64, centered, baseline at 540.5.
- Tagline: "Fuel smarter every ultra", Barlow Medium 18, centered, baseline at 581.5.
- Background circles: 8 white outlines, 2 pt, centered on the logo. Radius is 299 + 38 x i and opacity is 0.34 - 0.035 x i, for i = 0 to 7. They do not move.
- On other screen sizes, keep the logo and text sizes, center them, and scale vertical positions with the height.
- Barlow is not in the project yet (it is free under the SIL Open Font License). Ask before adding it.

## Logo shapes (200 x 200 box, center 100,100)

Angles are in degrees, clockwise from 12 o'clock.

**Ring:** a filled shape, not a stroke, because its thickness changes.
- Runs from 24 to 334 degrees. The outer edge is always radius 94.
- Thickness at angle a: `4 + 23 * pow((a - 24) / 310, 1.15)`, growing inward.
- Both ends are rounded, with a radius of half the thickness there.

**Dot:** radius 10, center (102.93, 16.05) at rest.

**Drop:** SVG path, moved by (59.86, 56.954):

```
M 26.087 0 C 26.136 0.058 40.78 17.43 48.103 35.069 C 43.387 35.884 39.152 38.134 35.906 41.705 C 31.774 46.251 29.575 52.559 29.575 59.844 C 29.575 65.481 31.009 71.646 33.314 77.236 C 30.985 77.908 28.554 78.26 26.087 78.26 C 19.168 78.26 12.533 75.511 7.641 70.619 C 2.749 65.727 0 59.092 0 52.173 C 0 30.917 26.087 0 26.087 0 Z
```

**Apple:** SVG path, moved by (94.44, 82.434):

```
M 30.174 17.601 C 31.012 7.543 38.555 0 50.289 0 C 51.407 0 51.826 0.698 51.547 2.095 C 50.289 9.22 46.099 14.249 39.393 17.601 C 51.966 12.572 63.7 20.954 63.7 34.364 C 63.7 46.937 55.318 63.7 46.099 66.214 C 40.232 67.891 36.041 63.7 31.85 63.7 C 27.659 63.7 23.468 67.891 17.601 66.214 C 8.382 63.7 0 46.937 0 34.364 C 0 21.792 7.543 14.249 17.601 14.249 C 22.63 14.249 26.821 16.763 30.174 17.601 Z
```

## Motion

Total 3.5 s: hold 0.3 s, one lap for 2.0 s, hold 1.2 s. The last hold can be cut to 0.4 s in the app.

One progress value `p` goes from 0 to 1 over the lap, with timing curve (0.45, 0.05, 0.25, 1.0). It drives both parts, so they stay together:

- **Dot:** rotates clockwise around the logo center by 360 x p degrees.
- **Ring:** visible only from -12 degrees up to -12 + 360 x p degrees. It follows about 14 degrees behind the dot. At p = 0 it is hidden, and at p = 1 it is whole.

Nothing else moves. Draw the ring as a `Shape` with `p` as `animatableData`, or mask the full ring with a trimmed circle (radius 80, line width 38, butt ends).

## App icon

Replace `YardByYard/Assets.xcassets/AppIcon.appiconset/AppIcon.png` with `AppIcon-1024.png`, keeping the name `AppIcon.png`.
