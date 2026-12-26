# KleptoMarket addon

The WoW Forever addon for the KleptoMarket app. This repo is public.

- Test: `lua5.1 tests/run.lua` and `luacheck .`

## Rules

- Plain Lua 5.1 for interface 16001, with no outside libraries.
- Never put a server address, a token, trades or how the Collector works anything out in this repo.
- The addon shows the Collector's figures and never works out a price, profit or confidence.
- Its buttons are on the auction house window only. It never reloads or opens by itself, and nothing alerts elsewhere in game.
- In chat it only answers `!price` and `!pc`, behind switches that start off. It sends prices only, and saves nothing about who asked. `ns.NewAnswers` in `Chat.lua` decides who answers without touching the game, so the tests can run several members at once. Raise its `VERSION` when the hidden message changes.
- `samples/Data.lua` is what the app writes. When its shape changes so that an older addon can't read it, raise `ns.FORMAT` here and in the app.
- `KleptoMarket_Data` is written by the app and never shipped, so an update leaves it alone.
- The user confirms every purchase with a second click, and never pays more than the total shown.
- `Prices.lua` and `Market.lua` don't touch the screen, so `tests/run.lua` can test them. An item's variant is the bonus number in its link.
- Money is a whole number of copper, per unit. In `Ledger.lua` a trade's total is for all its units.
- `Ledger.lua` only watches. It never records another player's name. A trade stays in `KleptoMarketDB.ledger` until `KleptoMarketData.received` says it has arrived.
- Inside a click, call the auction house before changing anything on screen. Otherwise the game blocks the call.
- Docs and comments describe only the current state. Git is the history.
- A tag `v<version>` publishes to GitHub, and the app installs it from there. The addon is not listed on addon sites.
- Commit messages follow Conventional Commits. Releases are `chore(release): <version>`. Ask before publishing one.
