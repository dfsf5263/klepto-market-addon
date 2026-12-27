# KleptoMarket addon

A WoW Forever addon that uses the deals, favorites and prices from the [KleptoMarket app](https://github.com/dfsf5263/klepto-market-app). Without the app, it has nothing to show.

## Prices on tooltips

Item tooltips show the cheapest auction and the market price in each auction house, and when the prices are from. If the item is one of the app's deals or has a price you asked to be told about, they say that too.

## Deals and favorites

**Deals and favorites**, above the auction house window, opens a list of both to the right of it. Choose an item to see what is for sale right now, then buy it:

- Goods that stack: the first click asks the auction house for the final total, the second click pays it. If the total went up in between, nothing is bought.
- Everything else: one auction at a time, also with a second click to confirm. Each version of gear with random stats, such as "of the Bear", counts as its own item.
- For a deal, it never offers anything above the most the app says to pay. For a favorite, the limit is your own price, if you set one.

## Price answers in chat

Someone types `!price` or `!pc` and an item link, and the addon answers in the same place:

> [Runecloth] Alliance: cheapest 4s 90c, market 5s 1c, 2,300 listed. Blackwater: none listed. (Prices from 18 min ago via Klepto Market)

- It works in guild chat, party chat and whispers, also from Battle.net friends. Each has its own switch in the game's **Options**, under **AddOns**, **Klepto Market**. All three start on.
- When several members have it on, only one answers in guild or party chat: the one with the newest prices. The addons agree on that through hidden messages, which hold the question's ID, the time of the prices and the character's name.
- It answers a person at most once every 5 seconds, and the same item once every 30 seconds in guild or party chat. It says nothing when its prices are more than a day old.
- It also answers in dungeons, raids, PvP matches and fights, except while the game hides chat from addons or stops them from sending it. A question missed then is not answered later.
- It only sends prices, never your deals, favorites or trades, and doesn't save who asked.

## Trades

The addon quietly records your own auction house trades for the app: what you buy, post, sell and cancel, what expires, and what you sell to a vendor after buying it at the auction house. Sales and expired auctions are recorded when you collect their mail. It never records other players' names, and everything stays on your PC until the app picks it up.

## Refresh

The button next to it says how old the prices are:

- **"Prices from 7:15 PM"**: the prices are up to date.
- **"New prices available: click to refresh"** in gold: an hourly update has probably come out since they were loaded.

The game reads new data only when the interface loads, so clicking the button reloads it. That takes a few seconds and closes the auction house. It never reloads by itself.

## Install

In the KleptoMarket app, open **Settings** and press **Install the addon**. The app then keeps it updated, unless you turn that off.

To do it by hand, unpack `KleptoMarket.zip` from the [newest release](https://github.com/dfsf5263/klepto-market-addon/releases/latest) into `World of Warcraft\_forever_\Interface\AddOns`.

## How it talks to the app

- The app writes a second small addon, `KleptoMarket_Data`, after each update. It isn't part of the download, so updating this addon never removes your prices. `samples/Data.lua` shows what is in it.
- The game saves `KleptoMarketDB` on a reload or logout, and the app reads that file.

## Test

```
lua5.1 tests/run.lua
```

KleptoMarket is not connected to or endorsed by Blizzard Entertainment.
