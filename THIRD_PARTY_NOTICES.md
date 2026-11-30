# Third-party notices

RDR2 Unofficial Companion is a free, unofficial fan project. It is not affiliated with, endorsed by or sponsored by
Rockstar Games or Take-Two Interactive. Red Dead Redemption, RDR2 and Rockstar Games are trademarks of Take-Two
Interactive Software, Inc. The plugin works in Story Mode only and pauses itself in Red Dead Online.

The project's own code is under the MIT license in [LICENSE](LICENSE). This file lists the third-party code and data it
uses and the terms each comes under.

## Game data

| Used for | Source | License |
|---|---|---|
| Shops and most collectible locations (`web/locations.js`) | [jeanropke/RDOMap](https://github.com/jeanropke/RDOMap) | Unlicense (public domain) |
| Legendary animal zones and the compendium list (`web/locations.js`, `web/compendium.js`) | [Evasion3356/Rampagio](https://github.com/Evasion3356/Rampagio) | MIT, Copyright (c) 2026 Evasion3356 |
| Legendary fish, treasure, cigarette cards, weapons, hats, rare items, points of interest (`web/locations.js`) | [the0neWhoKnocks/red-dead-redemption-2-map](https://github.com/the0neWhoKnocks/red-dead-redemption-2-map) | MIT, Copyright (c) 2020 the0neWhoKnocks |
| Animal notes, Trapper, Pearson and Fence items, camp recipes (iOS and Android guide) | [Northy151-91/RDR2-field-ledger](https://github.com/Northy151-91/RDR2-field-ledger) | MIT, Copyright (c) 2026 Northy151-91 |
| Animal model hashes and names (`web/models.js`) | [femga/rdr3_discoveries](https://github.com/femga/rdr3_discoveries) | No license published. Only the hash-to-model-name list is used; display names are this project's own |
| Animal, plant and fish descriptions (iOS and Android guide) | [LukyVj/rdr2-naturalist-almanac](https://github.com/LukyVj/rdr2-naturalist-almanac) | No license published |
| Game-to-map coordinate formula | [jeanropke/RDR2CollectorsMap](https://github.com/jeanropke/RDR2CollectorsMap) | Unlicense (public domain) |

The the0neWhoKnocks markers were collected from IGN's interactive RDR2 map.

## Rockstar Games content

The map tiles and the compendium animal photos are © Rockstar Games. They are not included in this repository or
the apps. Both are loaded at run time from Rockstar's Social Club servers (`s.rsg.sc`).

## Code

| Component | Used in | License |
|---|---|---|
| [Leaflet](https://leafletjs.com) 1.9.4 | Web dashboard (loaded from cdnjs) | BSD-2-Clause, Copyright (c) 2010-2023 Volodymyr Agafonkin, (c) 2010-2011 CloudMade |
| AndroidX Activity, Lifecycle, Compose UI, Foundation, Material 3, and Material Icons | Android app | Apache-2.0, Copyright The Android Open Source Project |
| Kotlin, kotlinx.coroutines, kotlinx.serialization | Android app | Apache-2.0, Copyright JetBrains s.r.o. |
| [OkHttp](https://square.github.io/okhttp/) and Okio | Android app | Apache-2.0, Copyright Square, Inc. |
| [ScriptHookRDR2](http://www.dev-c.com/rdr2/scripthookrdr2/) | Plugin, at run time | By Alexander Blade. Not included; users install it themselves |
| tungstenite, serde, serde_json, http, httparse, bytes, sha1, digest, rand, getrandom, thiserror, log, itoa, memchr, data-encoding and their dependencies | Plugin (Rust crates, compiled in) | MIT or Apache-2.0 (memchr: MIT or Unlicense). The license texts and copyright lines are in each crate's source on [crates.io](https://crates.io); `cargo metadata` lists the exact versions |

## MIT license text

The MIT-licensed components above are distributed under these terms, with their copyright lines as listed:

> Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated
> documentation files (the "Software"), to deal in the Software without restriction, including without limitation the
> rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit
> persons to whom the Software is furnished to do so, subject to the following conditions:
>
> The above copyright notice and this permission notice shall be included in all copies or substantial portions of the
> Software.
>
> THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE
> WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR
> COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR
> OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
